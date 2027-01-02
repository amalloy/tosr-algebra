-- | Core types and combinators for describing bridge relay systems.
--
-- Grounded directly in the finite set of 560 exact bridge shapes
-- (@Shape@ with @S + H + D + C = 13@).
module Tosr.Algebra
  ( -- * Bridge primitives
    Suit (..)
  , suitsHighToLow
  , suitSymbol
  , Shape (..)
  , shapeLen
  , formatShape
  , allShapes
  , universe
  , Bid (..)
  , Strain (..)
  , bidIndex
  , bidFromIndex
  , shiftBid
  , formatBid
  , formatBidAscii
  , parseLevel
  , parseStrain
  , parseBid
  , nextRelay

    -- * Context & RelaySystem AST
  , Context (..)
  , emptyContext
  , unshown
  , refineContext
  , RelaySystem (..)
  , shapePred
  , tell
  , tell_
  , then_
  , options
  , zoomTo

    -- * Expansion & Lookup
  , AuctionOutcome (..)
  , formatAuction
  , expandSystem
  , RelayIndex (..)
  , buildIndex
  , encodeShape
  , decodeAuction
  , unrepresentableShapes
  , overlappingShapes
  , ambiguousOutcomes

    -- * Compact Auction Trie (single source of truth for the trainer SPA)
  , AuctionTrie (..)
  , buildTrie
  , flattenTrie
  ) where

import Data.Char (digitToInt, isDigit, toUpper)
import Data.List (intercalate, sort)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Maybe (isNothing)
import Data.Set (Set)
import qualified Data.Set as Set

-- ---------------------------------------------------------------------------
-- Suits and Shapes
-- ---------------------------------------------------------------------------

-- | Bridge suits ordered lowest (Clubs) to highest (Spades).
data Suit = Clubs | Diamonds | Hearts | Spades
  deriving (Eq, Ord, Enum, Bounded, Show)

suitsHighToLow :: [Suit]
suitsHighToLow = [Spades, Hearts, Diamonds, Clubs]

suitSymbol :: Suit -> String
suitSymbol Clubs    = "♣"
suitSymbol Diamonds = "♦"
suitSymbol Hearts   = "♥"
suitSymbol Spades   = "♠"

suitLetter :: Suit -> String
suitLetter Clubs    = "C"
suitLetter Diamonds = "D"
suitLetter Hearts   = "H"
suitLetter Spades   = "S"

-- | Exact hand shape, with suit lengths summing to 13.
data Shape = Shape
  { shSpades   :: !Int
  , shHearts   :: !Int
  , shDiamonds :: !Int
  , shClubs    :: !Int
  }
  deriving (Eq, Ord, Show)

shapeLen :: Shape -> Suit -> Int
shapeLen sh Spades   = shSpades sh
shapeLen sh Hearts   = shHearts sh
shapeLen sh Diamonds = shDiamonds sh
shapeLen sh Clubs    = shClubs sh

formatShape :: Shape -> String
formatShape (Shape s h d c) = intercalate "=" (map show [s, h, d, c])

-- | All 560 exact bridge shapes (@C(13+3, 3) = 560@).
allShapes :: [Shape]
allShapes =
  [ Shape s h d c
  | s <- [0 .. 13]
  , h <- [0 .. 13 - s]
  , d <- [0 .. 13 - s - h]
  , let c = 13 - s - h - d
  ]

universe :: Set Shape
universe = Set.fromList allShapes

-- ---------------------------------------------------------------------------
-- Bids and step arithmetic
-- ---------------------------------------------------------------------------

data Strain = Suited !Suit | Notrump
  deriving (Eq, Ord, Show)

instance Enum Strain where
  fromEnum (Suited s) = fromEnum s
  fromEnum Notrump    = 4

  toEnum 4 = Notrump
  toEnum n = Suited (toEnum n)

instance Bounded Strain where
  minBound = Suited Clubs
  maxBound = Notrump

data Bid = Bid
  { bidLevel  :: !Int
  , bidStrain :: !Strain
  }
  deriving (Eq, Ord, Show)

bidIndex :: Bid -> Int
bidIndex (Bid lvl st) = (lvl - 1) * 5 + fromEnum st

bidFromIndex :: Int -> Bid
bidFromIndex idx
  | idx < 0 || idx > 34 = error ("Bid index out of range: " ++ show idx)
  | otherwise           = Bid (idx `div` 5 + 1) (toEnum (idx `mod` 5))

shiftBid :: Int -> Bid -> Bid
shiftBid n b = bidFromIndex (bidIndex b + n)

formatBid :: Bid -> String
formatBid (Bid lvl (Suited s)) = show lvl ++ suitSymbol s
formatBid (Bid lvl Notrump)    = show lvl ++ "NT"

formatBidAscii :: Bid -> String
formatBidAscii (Bid lvl (Suited s)) = show lvl ++ suitLetter s
formatBidAscii (Bid lvl Notrump)    = show lvl ++ "NT"

parseLevel :: Char -> Either String Int
parseLevel d
  | isDigit d && lvl >= 1 && lvl <= 7 = Right lvl
  | otherwise = Left ("Invalid bid level: " ++ [d])
  where
    lvl = digitToInt d

parseStrain :: String -> Either String Strain
parseStrain raw =
  case map toUpper raw of
    "C"  -> Right (Suited Clubs)
    "♣"  -> Right (Suited Clubs)
    "D"  -> Right (Suited Diamonds)
    "♦"  -> Right (Suited Diamonds)
    "H"  -> Right (Suited Hearts)
    "♥"  -> Right (Suited Hearts)
    "S"  -> Right (Suited Spades)
    "♠"  -> Right (Suited Spades)
    "NT" -> Right Notrump
    _    -> Left ("Invalid bid strain: " ++ raw)

parseBid :: String -> Either String Bid
parseBid raw =
  case filter (/= ' ') raw of
    (d : rest) -> liftA2 Bid (parseLevel d) (parseStrain rest)
    []         -> Left ("Cannot parse bid: " ++ raw)

-- | Opener's default cheapest relay after responder's bid.
-- Per Meta Rule 1: 3NT and 6NT are never relays (skip to 4♣ and 7♣).
-- Note: the 4♦ signoff flag is a *non-relay* break used after shape is
-- resolved (instead of asking controls), so it is outside the shape-showing
-- relay tree modeled here.
nextRelay :: Bid -> Bid
nextRelay b =
  case shiftBid 1 b of
    Bid 3 Notrump -> Bid 4 (Suited Clubs)
    Bid 6 Notrump -> Bid 7 (Suited Clubs)
    cand          -> cand

-- ---------------------------------------------------------------------------
-- Context: semantic role tracking for Symmetric Relay reuse
-- ---------------------------------------------------------------------------

data Context = Context
  { ctxShapes :: !(Set Shape)
  , ctxShown  :: ![Suit]      -- ^ Suits in semantic role order (primary first)
  , ctxTags   :: !(Set String)
  }
  deriving (Eq, Show)

emptyContext :: Context
emptyContext = Context universe [] Set.empty

-- | Unshown suits ordered HIGH to LOW (S, H, D, C).
unshown :: Context -> [Suit]
unshown ctx = filter (`notElem` ctxShown ctx) suitsHighToLow

shapePred :: (Shape -> Bool) -> Set Shape
shapePred p = Set.filter p universe

refineContext :: Set Shape -> Maybe [Suit] -> [String] -> Context -> Context
refineContext shs mShown addTags ctx =
  ctx
    { ctxShapes = Set.intersection (ctxShapes ctx) shs
    , ctxShown  = maybe (ctxShown ctx) id mShown
    , ctxTags   = Set.union (ctxTags ctx) (Set.fromList addTags)
    }

-- ---------------------------------------------------------------------------
-- RelaySystem AST / Combinators
-- ---------------------------------------------------------------------------

data RelaySystem = RelaySystem
  { rsLabel        :: !String
  , rsEvalCtx      :: Context -> Context
  , rsBranches     :: ![RelaySystem]
  , rsZoom         :: !(Maybe RelaySystem)
  , rsZoomControls :: !Bool
  , rsSkipRelay    :: !Bool
  , rsNote         :: !String
  }

tell
  :: String
  -> (Context -> Set Shape)
  -> Maybe (Context -> [Suit])
  -> [String]
  -> String
  -> Bool
  -> RelaySystem
tell label mkShapes mShownFn addTags note zoomCtrl =
  RelaySystem
    { rsLabel = label
    , rsEvalCtx = \ctx ->
        let shs = mkShapes ctx
            mSh = ($ ctx) <$> mShownFn
         in refineContext shs mSh addTags ctx
    , rsBranches = []
    , rsZoom = Nothing
    , rsZoomControls = zoomCtrl
    , rsSkipRelay = False
    , rsNote = note
    }

tell_ :: String -> (Context -> Set Shape) -> RelaySystem
tell_ label mkShapes = tell label mkShapes Nothing [] "" False

then_ :: RelaySystem -> RelaySystem -> RelaySystem
then_ hd body =
  RelaySystem
    { rsLabel        = rsLabel hd
    , rsEvalCtx      = rsEvalCtx hd
    , rsBranches     = rsBranches body
    , rsZoom         = rsZoom body
    , rsZoomControls = rsZoomControls hd || rsZoomControls body
    , rsSkipRelay    = rsSkipRelay body
    , rsNote         = if null (rsNote hd) then rsNote body else rsNote hd
    }

options :: [RelaySystem] -> RelaySystem
options choices =
  RelaySystem
    { rsLabel        = ""
    , rsEvalCtx      = id
    , rsBranches     = choices
    , rsZoom         = Nothing
    , rsZoomControls = False
    , rsSkipRelay    = False
    , rsNote         = ""
    }

-- | Step-indexed choice without an intermediate relay on the fallback path.
-- Crucially, when wrapping a single branch (non-empty label), its 'rsEvalCtx'
-- stays attached only to that explicit branch and never leaks into @fallback@.
zoomTo :: RelaySystem -> RelaySystem -> RelaySystem
zoomTo hd fallback =
  let isOpts = not (null (rsBranches hd)) && null (rsLabel hd)
      (lbl, evalC, explicit) =
        if isOpts
          then (rsLabel hd, rsEvalCtx hd, rsBranches hd)
          else ("", id, [hd])
   in RelaySystem
        { rsLabel        = lbl
        , rsEvalCtx      = evalC
        , rsBranches     = explicit
        , rsZoom         = Just fallback
        , rsZoomControls = False
        , rsSkipRelay    = False
        , rsNote         = ""
        }

-- ---------------------------------------------------------------------------
-- Expansion & Lookup
-- ---------------------------------------------------------------------------

data AuctionOutcome = AuctionOutcome
  { aoBids         :: ![Bid]
  , aoContext      :: !Context
  , aoLabels       :: ![String]
  , aoBidLabels    :: ![(Bid, [String])]   -- ^ Per-bid labels (zoomed bids carry multiple)
  , aoNote         :: !String
  , aoZoomControls :: !Bool
  }
  deriving (Eq, Show)

instance Ord AuctionOutcome where
  compare a b = compare (aoBids a) (aoBids b)

formatAuction :: [Bid] -> String
formatAuction = intercalate " - " . map formatBid

expandSystem :: RelaySystem -> [AuctionOutcome]
expandSystem root = go root emptyContext [Bid 1 (Suited Clubs)] (Bid 1 (Suited Hearts)) [] [] [] False
  where
    go node ctx prefix startBid labels bidLabels pending includeRelay =
      let curCtx     = rsEvalCtx node ctx
          nodeLbls   = if null (rsLabel node) then [] else [rsLabel node]
          curLabels  = labels ++ nodeLbls
          curPending = pending ++ nodeLbls
       in if null (rsBranches node) && isNothing (rsZoom node)
            then
              if Set.null (ctxShapes curCtx)
                then []
                else
                  let finalBidLabels =
                        case prefix of
                          [] -> bidLabels
                          _  -> bidLabels ++ [(last prefix, curPending)]
                   in [ AuctionOutcome
                          { aoBids         = prefix
                          , aoContext      = curCtx
                          , aoLabels       = curLabels
                          , aoBidLabels    = finalBidLabels
                          , aoNote         = rsNote node
                          , aoZoomControls = rsZoomControls node
                          }
                      ]
            else
              let (curPrefix, curBid, flushedBidLabels, nextPending) =
                    if includeRelay && not (rsSkipRelay node)
                      then
                        let r       = nextRelay (last prefix)
                            flushed = bidLabels ++ [(last prefix, curPending)]
                            withRel = flushed ++ [(r, [])]
                         in (prefix ++ [r], shiftBid 1 r, withRel, [])
                      else (prefix, startBid, bidLabels, curPending)
                  branchResults =
                    concat
                      [ let respBid = shiftBid i curBid
                         in go br curCtx (curPrefix ++ [respBid]) (shiftBid 1 respBid) curLabels flushedBidLabels nextPending True
                      | (i, br) <- zip [0 ..] (rsBranches node)
                      ]
                  zoomResults =
                    case rsZoom node of
                      Nothing -> []
                      Just z  ->
                        let zStart = shiftBid (length (rsBranches node)) curBid
                         in go z curCtx curPrefix zStart curLabels flushedBidLabels nextPending False
               in branchResults ++ zoomResults

data RelayIndex = RelayIndex
  { riOutcomes  :: ![AuctionOutcome]
  , riByShape   :: !(Map Shape [AuctionOutcome])
  , riByAuction :: !(Map [Bid] AuctionOutcome)
  }

buildIndex :: RelaySystem -> RelayIndex
buildIndex root =
  let outcomes = expandSystem root
      byAuc    = Map.fromList [(aoBids o, o) | o <- outcomes]
      bySh     =
        Map.fromListWith
          (++)
          [ (sh, [o])
          | o <- outcomes
          , sh <- Set.toList (ctxShapes (aoContext o))
          ]
   in RelayIndex outcomes bySh byAuc

encodeShape :: RelayIndex -> Shape -> [AuctionOutcome]
encodeShape idx sh = Map.findWithDefault [] sh (riByShape idx)

decodeAuction :: RelayIndex -> [Bid] -> Maybe AuctionOutcome
decodeAuction idx bids = Map.lookup bids (riByAuction idx)

unrepresentableShapes :: RelayIndex -> Set Shape
unrepresentableShapes idx = Set.difference universe (Map.keysSet (riByShape idx))

overlappingShapes :: RelayIndex -> Map Shape [AuctionOutcome]
overlappingShapes idx = Map.filter (\xs -> length xs > 1) (riByShape idx)

ambiguousOutcomes :: RelayIndex -> [AuctionOutcome]
ambiguousOutcomes idx = filter (\o -> Set.size (ctxShapes (aoContext o)) > 1) (riOutcomes idx)

-- ---------------------------------------------------------------------------
-- Compact Auction Trie (deduplicates shared prefixes and bid meanings)
-- ---------------------------------------------------------------------------

-- | Each node represents the state right after a single bid in the auction.
-- Every bid's meaning is stored *once* on its own node; exact shapes live only
-- at the leaves. When @zoomTo@ skips a question, all combined meanings live
-- on the single zoomed bid.
data AuctionTrie = AuctionTrie
  { trLabels       :: ![String]
  , trNote         :: !String
  , trZoomControls :: !Bool
  , trShapes       :: ![Shape]
  , trChildren     :: !(Map Bid AuctionTrie)
  }
  deriving (Eq, Show)

emptyTrie :: AuctionTrie
emptyTrie = AuctionTrie [] "" False [] Map.empty

buildTrie :: RelaySystem -> AuctionTrie
buildTrie root =
  let outcomes = expandSystem root
      rootNode = AuctionTrie ["Strong 1♣ (positive response)"] "" False [] Map.empty
   in foldl insertOutcome rootNode outcomes
  where
    insertOutcome :: AuctionTrie -> AuctionOutcome -> AuctionTrie
    insertOutcome tr o =
      let edges  = aoBidLabels o
          shapes = sort (Set.toList (ctxShapes (aoContext o)))
       in goInsert tr edges shapes (aoNote o) (aoZoomControls o)

    goInsert :: AuctionTrie -> [(Bid, [String])] -> [Shape] -> String -> Bool -> AuctionTrie
    goInsert tr [] shapes note zc =
      tr
        { trShapes       = shapes
        , trNote         = if null note then trNote tr else note
        , trZoomControls = zc || trZoomControls tr
        }
    goInsert tr ((b, lbls) : rest) shapes note zc =
      let existing = Map.findWithDefault emptyTrie b (trChildren tr)
          withLbl  = if null (trLabels existing) && not (null lbls)
                       then existing { trLabels = lbls }
                       else existing
          updated  = goInsert withLbl rest shapes note zc
       in tr { trChildren = Map.insert b updated (trChildren tr) }

-- | Flatten a trie back into @(bids, labels, shapes, note, zoomControls)@ tuples
-- (used by the @trie/roundtrip@ test).
flattenTrie :: AuctionTrie -> [([Bid], [String], [Shape], String, Bool)]
flattenTrie = go [Bid 1 (Suited Clubs)] []
  where
    go prefix labels tr
      | Map.null (trChildren tr) && not (null (trShapes tr)) =
          [(prefix, labels, trShapes tr, trNote tr, trZoomControls tr)]
      | otherwise =
          concat
            [ go (prefix ++ [b]) (labels ++ trLabels child) child
            | (b, child) <- Map.toAscList (trChildren tr)
            ]
