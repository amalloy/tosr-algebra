-- | Core types and combinators for describing bridge relay systems.
--
-- Grounded directly in the finite set of 560 exact bridge shapes
-- (@Shape@ with @S + H + D + C = 13@).
module Tosr.Relay
  ( -- * Bridge primitives
    Suit (..)
  , suitsHighToLow
  , suitSymbol
  , SuitPos (..)
  , Color (..)
  , suitColor
  , Rank (..)
  , suitRank
  , SuitShape (..)
  , suitShape
  , SuitProperty (..)
  , sharesProperty
  , Shape (..)
  , shapeLen
  , formatShape
  , exactShape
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

    -- * High-level hand-shape combinators
  , balancedShapes
  , is4432Sharing
  , hasSuitLength
  , oneSuitedShapes
  , twoSuitedShapes
  , reverserShapes
  , normalTwoSuiterShapes
  , longLeggedShapes
  , threeSuitedShapes
  , threeSuitedWithShapes
  , anyOf

    -- * Context & context-relative shape combinators
  , Context (..)
  , emptyContext
  , unshown
  , oneSuiterShortage
  , oneSuiterEven
  , oneSuiter7222
  , oneSuiter6322
  , oneSuiterExact
  , oneSuiter7321
  , shortLeggedShortage
  , shortLeggedEven
  , shortLeggedExact
  , longLeggedShortage
  , longLeggedEven11
  , longLegged6511
  , longLeggedExact
  , threeSuiterShortage
  , threeSuiter4441
  , threeSuiter5440

    -- * RelaySystem AST & combinators
  , Transition (..)
  , RelaySystem (..)
  , tell
  , tellShapes
  , settingShown
  , withNote
  , zoomsControls
  , then_
  , options
  , optionsZooming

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

import Control.Applicative ((<|>))
import Data.Char (digitToInt, isDigit, toUpper)
import Data.List (intercalate, sort, sortBy)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Maybe (isNothing)
import Data.Ord (Down (..), comparing)
import Data.Set (Set)
import qualified Data.Set as Set

-- ---------------------------------------------------------------------------
-- Suits, properties, and Shapes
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

-- | Relative position among unshown (or remaining) suits ordered high-to-low.
data SuitPos = High | Middle | Low
  deriving (Eq, Ord, Show)

pickPos :: SuitPos -> [Suit] -> Suit
pickPos High   (u : _)        = u
pickPos Middle (_ : u : _)    = u
pickPos Low    xs@(_ : _)     = last xs
pickPos pos    xs             = error ("Cannot pick " ++ show pos ++ " from " ++ show xs)

-- | CRASH suit classification properties.
data Color = Black | Red
  deriving (Eq, Show)

suitColor :: Suit -> Color
suitColor Spades   = Black
suitColor Clubs    = Black
suitColor Hearts   = Red
suitColor Diamonds = Red

data Rank = Minor | Major
  deriving (Eq, Show)

suitRank :: Suit -> Rank
suitRank Spades   = Major
suitRank Hearts   = Major
suitRank Diamonds = Minor
suitRank Clubs    = Minor

data SuitShape = Pointed | Rounded
  deriving (Eq, Show)

suitShape :: Suit -> SuitShape
suitShape Spades   = Pointed
suitShape Diamonds = Pointed
suitShape Hearts   = Rounded
suitShape Clubs    = Rounded

data SuitProperty = SameColor | SameRank | SameShape
  deriving (Eq, Show)

sharesProperty :: SuitProperty -> Suit -> Suit -> Bool
sharesProperty SameColor a b = suitColor a == suitColor b
sharesProperty SameRank  a b = suitRank a  == suitRank b
sharesProperty SameShape a b = suitShape a == suitShape b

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

exactShape :: Int -> Int -> Int -> Int -> Set Shape
exactShape s h d c = Set.singleton (Shape s h d c)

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

sortedLens :: Shape -> [Int]
sortedLens (Shape s h d c) = sortBy (comparing Down) [s, h, d, c]

shapePred :: (Shape -> Bool) -> Set Shape
shapePred p = Set.filter p universe

anyOf :: [Set Shape] -> Set Shape
anyOf = Set.unions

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
-- High-level hand-shape predicates (hiding Shape representation)
-- ---------------------------------------------------------------------------

hasSuitLength :: Suit -> Int -> Set Shape
hasSuitLength s n = shapePred (\sh -> shapeLen sh s == n)

balancedShapes :: Set Shape
balancedShapes = shapePred (\sh -> sortedLens sh `elem` [[4, 4, 3, 2], [4, 3, 3, 3]])

is4432Sharing :: SuitProperty -> Set Shape
is4432Sharing prop = shapePred $ \sh ->
  sortedLens sh == [4, 4, 3, 2]
    && case [s | s <- suitsHighToLow, shapeLen sh s == 4] of
      [a, b] -> sharesProperty prop a b
      _      -> False

is1SuitedP :: Suit -> Shape -> Bool
is1SuitedP suit sh =
  let l = shapeLen sh suit
   in l >= 5 && l <= 7 && all (\s -> s == suit || shapeLen sh s <= 3) suitsHighToLow

oneSuitedShapes :: Suit -> Set Shape
oneSuitedShapes suit = shapePred (is1SuitedP suit)

is2SuitedP :: Suit -> Suit -> Shape -> Bool
is2SuitedP s1 s2 sh =
  let l1 = shapeLen sh s1
      l2 = shapeLen sh s2
   in l1 < 8
        && l2 < 8
        && max l1 l2 >= 5
        && min l1 l2 >= 4
        && all (\s -> s == s1 || s == s2 || shapeLen sh s < 4) suitsHighToLow
        && sortedLens sh /= [7, 4, 1, 1]

twoSuitedShapes :: Suit -> Suit -> Set Shape
twoSuitedShapes s1 s2 = shapePred (is2SuitedP s1 s2)

reverserShapes :: Suit -> Suit -> Set Shape
reverserShapes hi lo = shapePred $ \sh ->
  is2SuitedP hi lo sh && shapeLen sh hi == 4 && shapeLen sh lo >= 5

normalTwoSuiterShapes :: Suit -> Suit -> Set Shape
normalTwoSuiterShapes hi lo = shapePred $ \sh ->
  is2SuitedP hi lo sh && shapeLen sh hi >= 5 && shapeLen sh lo == 4

isLongLeggedP :: Suit -> Suit -> Shape -> Bool
isLongLeggedP s1 s2 sh =
  is2SuitedP s1 s2 sh && shapeLen sh s1 >= 5 && shapeLen sh s2 >= 5

longLeggedShapes :: Suit -> Suit -> Set Shape
longLeggedShapes s1 s2 = shapePred (isLongLeggedP s1 s2)

is3SuitedP :: Shape -> Bool
is3SuitedP sh = sortedLens sh `elem` [[4, 4, 4, 1], [5, 4, 4, 0]]

threeSuitedShapes :: Set Shape
threeSuitedShapes = shapePred is3SuitedP

threeSuitedWithShapes :: Suit -> Suit -> Set Shape
threeSuitedWithShapes s1 s2 = shapePred $ \sh ->
  is3SuitedP sh && shapeLen sh s1 >= 4 && shapeLen sh s2 >= 4

-- ---------------------------------------------------------------------------
-- Context: semantic role tracking for Symmetric Relay reuse
-- ---------------------------------------------------------------------------

data Context = Context
  { ctxShapes :: !(Set Shape)
  , ctxShown  :: ![Suit]      -- ^ Suits in semantic role order (primary first)
  }
  deriving (Eq, Show)

emptyContext :: Context
emptyContext = Context universe []

-- | Unshown suits ordered HIGH to LOW (S, H, D, C).
unshown :: Context -> [Suit]
unshown ctx = filter (`notElem` ctxShown ctx) suitsHighToLow

withShown1 :: Context -> (Suit -> a) -> a
withShown1 ctx f =
  case ctxShown ctx of
    (p : _) -> f p
    []      -> error "Expected at least 1 shown suit in Context"

withShown2 :: Context -> (Suit -> Suit -> a) -> a
withShown2 ctx f =
  case ctxShown ctx of
    (p : s : _) -> f p s
    _           -> error "Expected at least 2 shown suits in Context"

-- ---------------------------------------------------------------------------
-- Context-relative shape combinators (for reusable relay sub-trees)
-- ---------------------------------------------------------------------------

-- | 1-suiter shortage at @pos@ among the 3 unshown suits.
-- When @include7222@ is True, 7222 hands are grouped with high shortage.
oneSuiterShortage :: Bool -> SuitPos -> Context -> Set Shape
oneSuiterShortage include7222 pos ctx =
  withShown1 ctx $ \p ->
    let un     = unshown ctx
        shortS = pickPos pos un
        others = filter (/= shortS) un
     in shapePred $ \sh ->
          is1SuitedP p sh
            && ( all (\s -> shapeLen sh shortS < shapeLen sh s) others
                   || (include7222 && shapeLen sh p == 7 && all (\s -> shapeLen sh s == 2) un)
               )

oneSuiterEven :: Context -> Set Shape
oneSuiterEven ctx =
  withShown1 ctx $ \p ->
    let un = unshown ctx
     in shapePred $ \sh ->
          is1SuitedP p sh
            && shapeLen sh p == 6
            && sort (map (shapeLen sh) un) == [2, 2, 3]

oneSuiter7222 :: Context -> Set Shape
oneSuiter7222 ctx =
  withShown1 ctx $ \p ->
    let un = unshown ctx
     in shapePred $ \sh -> shapeLen sh p == 7 && all (\s -> shapeLen sh s == 2) un

oneSuiter6322 :: SuitPos -> Context -> Set Shape
oneSuiter6322 threePos ctx =
  withShown1 ctx $ \p ->
    let un     = unshown ctx
        threeS = pickPos threePos un
     in shapePred $ \sh ->
          shapeLen sh p == 6
            && shapeLen sh threeS == 3
            && all (\s -> s == threeS || shapeLen sh s == 2) un

-- | 1-suiter exact pattern where @shortPos@ is the singleton/void/doubleton.
oneSuiterExact :: Int -> Int -> SuitPos -> Context -> Set Shape
oneSuiterExact primaryLen shortLen shortPos ctx =
  withShown1 ctx $ \p ->
    let un     = unshown ctx
        shortS = pickPos shortPos un
     in shapePred $ \sh ->
          shapeLen sh p == primaryLen
            && shapeLen sh shortS == shortLen
            && all (\s -> s == shortS || shapeLen sh s == 3) un

-- | 1-suiter 7(32)1 pattern (3-2 side-suit residue intentionally unresolved).
oneSuiter7321 :: SuitPos -> Context -> Set Shape
oneSuiter7321 shortPos ctx =
  withShown1 ctx $ \p ->
    let un     = unshown ctx
        shortS = pickPos shortPos un
     in shapePred $ \sh ->
          shapeLen sh p == 7
            && shapeLen sh shortS == 1
            && sort [shapeLen sh s | s <- un, s /= shortS] == [2, 3]

-- | Short-legged (5+/4) 2-suiter shortage at @pos@ (High or Low), excluding 7411.
shortLeggedShortage :: SuitPos -> Context -> Set Shape
shortLeggedShortage pos ctx =
  withShown2 ctx $ \p sec ->
    let shortS = pickPos pos (unshown ctx)
     in shapePred $ \sh ->
          shapeLen sh p >= 5
            && shapeLen sh sec == 4
            && shapeLen sh shortS <= 1
            && sortedLens sh /= [7, 4, 1, 1]

-- | Short-legged even shortage (5422).
shortLeggedEven :: Context -> Set Shape
shortLeggedEven ctx =
  withShown2 ctx $ \p sec ->
    let un = unshown ctx
     in shapePred $ \sh ->
          shapeLen sh p == 5
            && shapeLen sh sec == 4
            && all (\s -> shapeLen sh s == 2) un

-- | Short-legged exact pattern: @primaryLen@, @secLen@, @otherLen@, @shortLen@.
shortLeggedExact :: Int -> Int -> Int -> Int -> SuitPos -> Context -> Set Shape
shortLeggedExact pLen sLen otherLen shortLen shortPos ctx =
  withShown2 ctx $ \p sec ->
    let un     = unshown ctx
        shortS = pickPos shortPos un
        otherS = pickPos (if shortPos == High then Low else High) un
     in shapePred $ \sh ->
          shapeLen sh p == pLen
            && shapeLen sh sec == sLen
            && shapeLen sh otherS == otherLen
            && shapeLen sh shortS == shortLen

-- | Long-legged (5+/5+) shortage at @pos@ (High or Low), excluding 1-1.
longLeggedShortage :: SuitPos -> Context -> Set Shape
longLeggedShortage pos ctx =
  withShown2 ctx $ \s1 s2 ->
    let un     = unshown ctx
        shortS = pickPos pos un
     in shapePred $ \sh ->
          isLongLeggedP s1 s2 sh
            && shapeLen sh shortS <= 1
            && not (all (\s -> shapeLen sh s == 1) un)

-- | Long-legged even shortage (1-1 in both unshown suits).
longLeggedEven11 :: Context -> Set Shape
longLeggedEven11 ctx =
  withShown2 ctx $ \s1 s2 ->
    let un = unshown ctx
     in shapePred $ \sh ->
          isLongLeggedP s1 s2 sh && all (\s -> shapeLen sh s == 1) un

-- | Long-legged 6511 / 5611 where @longerPos@ (High or Low) names the 6-card suit.
longLegged6511 :: SuitPos -> Context -> Set Shape
longLegged6511 longerPos ctx =
  withShown2 ctx $ \s1 s2 ->
    let (hiS, loS) = if s1 > s2 then (s1, s2) else (s2, s1)
        (hiL, loL) = if longerPos == High then (6, 5) else (5, 6)
        un         = unshown ctx
     in shapePred $ \sh ->
          shapeLen sh hiS == hiL
            && shapeLen sh loS == loL
            && all (\s -> shapeLen sh s == 1) un

-- | Long-legged exact pattern with @hiL@ in the higher shown suit and @loL@ in the lower.
longLeggedExact :: Int -> Int -> Int -> Int -> SuitPos -> Context -> Set Shape
longLeggedExact hiL loL otherL shortL shortPos ctx =
  withShown2 ctx $ \s1 s2 ->
    let (hiS, loS) = if s1 > s2 then (s1, s2) else (s2, s1)
        un         = unshown ctx
        shortS     = pickPos shortPos un
        otherS     = pickPos (if shortPos == High then Low else High) un
     in shapePred $ \sh ->
          shapeLen sh hiS == hiL
            && shapeLen sh loS == loL
            && shapeLen sh otherS == otherL
            && shapeLen sh shortS == shortL

-- | 3-suiter shortage at @pos@ (High or Low) among the 2 unshown suits.
threeSuiterShortage :: SuitPos -> Context -> Set Shape
threeSuiterShortage pos ctx =
  let shortS = pickPos pos (unshown ctx)
   in shapePred $ \sh ->
        is3SuitedP sh
          && shapeLen sh shortS <= 1
          && all (\s -> shapeLen sh s >= 4) (ctxShown ctx)

threeSuiter4441 :: SuitPos -> Context -> Set Shape
threeSuiter4441 shortPos ctx =
  let shortS = pickPos shortPos (unshown ctx)
   in shapePred $ \sh ->
        shapeLen sh shortS == 1
          && all (\s -> s == shortS || shapeLen sh s == 4) suitsHighToLow

-- | 3-suiter 5440 where @shortPos@ picks the void from the 2 unshown suits
-- and @longPos@ picks the 5-card suit from the remaining 3 suits (High/Middle/Low).
threeSuiter5440 :: SuitPos -> SuitPos -> Context -> Set Shape
threeSuiter5440 shortPos longPos ctx =
  let shortS    = pickPos shortPos (unshown ctx)
      longSuits = filter (/= shortS) suitsHighToLow
      longS     = pickPos longPos longSuits
   in shapePred $ \sh ->
        shapeLen sh shortS == 0
          && shapeLen sh longS == 5
          && all (\s -> s == shortS || s == longS || shapeLen sh s == 4) suitsHighToLow

-- ---------------------------------------------------------------------------
-- RelaySystem AST & combinators
-- ---------------------------------------------------------------------------

-- | Whether entering a branch follows an opener 'Relay' or is a direct 'Zoom'
-- (no intermediate relay).
data Transition = Relay | Zoom
  deriving (Eq, Ord, Show)

data RelaySystem = RelaySystem
  { rsLabel        :: !String
  , rsEvalCtx      :: Context -> Context
  , rsBranches     :: ![RelaySystem]
  , rsZoom         :: !(Maybe RelaySystem)
  , rsZoomControls :: !Bool
  , rsTransition   :: !Transition
  , rsNote         :: !(Maybe String)
  }

tell :: String -> (Context -> Set Shape) -> RelaySystem
tell label mkShapes =
  RelaySystem
    { rsLabel = label
    , rsEvalCtx = \ctx -> ctx { ctxShapes = Set.intersection (ctxShapes ctx) (mkShapes ctx) }
    , rsBranches = []
    , rsZoom = Nothing
    , rsZoomControls = False
    , rsTransition = Relay
    , rsNote = Nothing
    }

tellShapes :: String -> Set Shape -> RelaySystem
tellShapes label shs = tell label (const shs)

settingShown :: [Suit] -> RelaySystem -> RelaySystem
settingShown suits rs =
  rs { rsEvalCtx = \ctx -> (rsEvalCtx rs ctx) { ctxShown = suits } }

withNote :: String -> RelaySystem -> RelaySystem
withNote msg rs = rs { rsNote = Just msg }

zoomsControls :: RelaySystem -> RelaySystem
zoomsControls rs = rs { rsZoomControls = True }

infixr 1 `then_`

then_ :: RelaySystem -> RelaySystem -> RelaySystem
then_ hd body =
  RelaySystem
    { rsLabel        = rsLabel hd
    , rsEvalCtx      = rsEvalCtx hd
    , rsBranches     = rsBranches body
    , rsZoom         = rsZoom body
    , rsZoomControls = rsZoomControls hd || rsZoomControls body
    , rsTransition   = rsTransition body
    , rsNote         = rsNote hd <|> rsNote body
    }

options :: [RelaySystem] -> RelaySystem
options choices =
  RelaySystem
    { rsLabel        = ""
    , rsEvalCtx      = id
    , rsBranches     = choices
    , rsZoom         = Nothing
    , rsZoomControls = False
    , rsTransition   = Relay
    , rsNote         = Nothing
    }

-- | Like 'options', except the final choice is reached by zooming directly
-- (skipping an intermediate opener relay automatically).
optionsZooming :: [RelaySystem] -> RelaySystem
optionsZooming [] = error "optionsZooming requires at least one branch"
optionsZooming xs =
  RelaySystem
    { rsLabel        = ""
    , rsEvalCtx      = id
    , rsBranches     = init xs
    , rsZoom         = Just ((last xs) { rsTransition = Zoom })
    , rsZoomControls = False
    , rsTransition   = Relay
    , rsNote         = Nothing
    }

-- ---------------------------------------------------------------------------
-- Expansion & Lookup
-- ---------------------------------------------------------------------------

data AuctionOutcome = AuctionOutcome
  { aoBids         :: ![Bid]
  , aoContext      :: !Context
  , aoLabels       :: ![String]
  , aoBidLabels    :: ![(Bid, [String])]   -- ^ Per-bid labels (zoomed bids carry multiple)
  , aoNote         :: !(Maybe String)
  , aoZoomControls :: !Bool
  }
  deriving (Eq, Show)

instance Ord AuctionOutcome where
  compare a b = compare (aoBids a) (aoBids b)

formatAuction :: [Bid] -> String
formatAuction = intercalate " - " . map formatBid

expandSystem :: RelaySystem -> [AuctionOutcome]
expandSystem root = go root emptyContext [Bid 1 (Suited Clubs)] (Bid 1 (Suited Hearts)) [] [] [] Zoom
  where
    go node ctx prefix startBid labels bidLabels pending incoming =
      let curCtx     = rsEvalCtx node ctx
          nodeLbls   = [rsLabel node | not (null (rsLabel node))]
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
                    case (incoming, rsTransition node) of
                      (Relay, Relay) ->
                        let r       = nextRelay (last prefix)
                            flushed = bidLabels ++ [(last prefix, curPending)]
                            withRel = flushed ++ [(r, [])]
                         in (prefix ++ [r], shiftBid 1 r, withRel, [])
                      _ ->
                        (prefix, startBid, bidLabels, curPending)
                  branchResults =
                    concat
                      [ let respBid = shiftBid i curBid
                         in go br curCtx (curPrefix ++ [respBid]) (shiftBid 1 respBid) curLabels flushedBidLabels nextPending Relay
                      | (i, br) <- zip [0 ..] (rsBranches node)
                      ]
                  zoomResults =
                    case rsZoom node of
                      Nothing -> []
                      Just z  ->
                        let zStart = shiftBid (length (rsBranches node)) curBid
                         in go z curCtx curPrefix zStart curLabels flushedBidLabels nextPending Zoom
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
-- at the leaves. When a question is zoomed, all combined meanings live on the
-- single zoomed bid.
data AuctionTrie = AuctionTrie
  { trLabels       :: ![String]
  , trNote         :: !(Maybe String)
  , trZoomControls :: !Bool
  , trShapes       :: ![Shape]
  , trChildren     :: !(Map Bid AuctionTrie)
  }
  deriving (Eq, Show)

emptyTrie :: AuctionTrie
emptyTrie = AuctionTrie [] Nothing False [] Map.empty

buildTrie :: RelaySystem -> AuctionTrie
buildTrie root =
  let outcomes = expandSystem root
      rootNode = AuctionTrie ["Strong 1♣ (positive response)"] Nothing False [] Map.empty
   in foldl insertOutcome rootNode outcomes
  where
    insertOutcome :: AuctionTrie -> AuctionOutcome -> AuctionTrie
    insertOutcome tr o =
      let edges  = aoBidLabels o
          shapes = sort (Set.toList (ctxShapes (aoContext o)))
       in goInsert tr edges shapes (aoNote o) (aoZoomControls o)

    goInsert :: AuctionTrie -> [(Bid, [String])] -> [Shape] -> Maybe String -> Bool -> AuctionTrie
    goInsert tr [] shapes note zc =
      tr
        { trShapes       = shapes
        , trNote         = note <|> trNote tr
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
flattenTrie :: AuctionTrie -> [([Bid], [String], [Shape], Maybe String, Bool)]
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
