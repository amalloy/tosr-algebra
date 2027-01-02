module Main (main) where

import Control.Monad (unless)
import Data.Foldable (traverse_)
import Data.List (sort, sortBy)
import qualified Data.Map.Strict as Map
import Data.Ord (Down (..), comparing)
import qualified Data.Set as Set
import System.Exit (exitFailure)
import Tosr.Relay
import Tosr.System (tosrSystem)

assertEq :: (Eq a, Show a) => String -> a -> a -> IO ()
assertEq name expected actual =
  unless (expected == actual) $ do
    putStrLn ("FAIL: " ++ name)
    putStrLn ("  expected: " ++ show expected)
    putStrLn ("  actual:   " ++ show actual)
    exitFailure

assertTrue :: String -> Bool -> IO ()
assertTrue name cond =
  unless cond $ do
    putStrLn ("FAIL: " ++ name)
    exitFailure

mustBids :: String -> [Bid]
mustBids s =
  case traverse parseBid (words (map (\c -> if c == '-' then ' ' else c) s)) of
    Right bs -> bs
    Left err -> error err

sortedLens :: Shape -> [Int]
sortedLens (Shape s h d c) = sortBy (comparing Down) [s, h, d, c]

testPrimitives :: IO ()
testPrimitives = do
  assertEq "universe size" 560 (Set.size universe)

  -- Bid parsing & formatting round-trip
  traverse_ (\i -> do
    let bid = bidFromIndex i
    assertEq ("parseBid ASCII " ++ formatBidAscii bid) (Right bid) (parseBid (formatBidAscii bid))
    assertEq ("parseBid sym " ++ formatBid bid) (Right bid) (parseBid (formatBid bid))
    ) [0 .. 34]

  -- Relay skipping laws
  assertEq "relay/skip-3nt" (Bid 4 (Suited Clubs)) (nextRelay (Bid 3 (Suited Spades)))
  assertEq "relay/skip-6nt" (Bid 7 (Suited Clubs)) (nextRelay (Bid 6 (Suited Spades)))
  traverse_ (\i -> let bid = bidFromIndex i in assertTrue "relay/monotonic" (nextRelay bid > bid)) [0 .. 33]

testTosrSystem :: IO ()
testTosrSystem = do
  let idx = buildIndex tosrSystem
      overlaps = overlappingShapes idx
  unless (Map.null overlaps) $ do
    putStrLn ("FAIL: overlapping shapes: " ++ show (take 10 (Map.toList overlaps)))
    exitFailure

  let unrep = Set.toList (unrepresentableShapes idx)
      maxTwoSum sh = case sortedLens sh of
        (a : b : _) -> a + b
        _           -> 0
      unexpected = filter (\sh -> maximum (sortedLens sh) < 8 && maxTwoSum sh < 12 && sortedLens sh /= [7, 4, 1, 1]) unrep
  assertEq "unrepresentable only 8+/12+/7411" [] unexpected

  let amb = ambiguousOutcomes idx
  assertEq "ambiguous count" 12 (length amb)
  traverse_ (\o -> do
    let pats = Set.fromList (map sortedLens (Set.toList (ctxShapes (aoContext o))))
    assertEq ("ambiguous pattern " ++ formatAuction (aoBids o)) (Set.singleton [7, 3, 2, 1]) pats
    ) amb

  -- Trie round-trip check
  let expectedFlat =
        sort
          [ (aoBids o, aoLabels o, sort (Set.toList (ctxShapes (aoContext o))), aoNote o, aoZoomControls o)
          | o <- riOutcomes idx
          ]
      actualFlat = sort (flattenTrie (buildTrie tosrSystem))
  assertEq "trie/roundtrip" expectedFlat actualFlat

  -- All 34 example auctions from michael-tosr-writerup.pdf (with f3956d4 ordering fixes)
  let cases =
        [ (Shape 5 2 3 3, "1C-1H-1S-2S-2NT-3D")
        , (Shape 5 3 2 3, "1C-1H-1S-2NT-3C-3D")
        , (Shape 5 3 3 2, "1C-1H-1S-3D")
        , (Shape 2 5 3 3, "1C-1NT-2C-2S-2NT-3D")
        , (Shape 3 5 2 3, "1C-1NT-2C-2NT-3C-3D")
        , (Shape 3 5 3 2, "1C-1NT-2C-3D")
        , (Shape 6 1 3 3, "1C-1H-1S-2S-2NT-3H")
        , (Shape 6 3 1 3, "1C-1H-1S-2NT-3C-3H")
        , (Shape 6 3 3 1, "1C-1H-1S-3H")
        , (Shape 6 2 2 3, "1C-1H-1S-3C-3D-3H")
        , (Shape 6 2 3 2, "1C-1H-1S-3C-3D-3S")
        , (Shape 6 3 2 2, "1C-1H-1S-3C-3D-3NT")
        , (Shape 2 4 4 3, "1C-1S-1NT-2D-2H-2NT")
        , (Shape 2 3 4 4, "1C-1S-1NT-2H-2S-2NT")
        , (Shape 2 4 3 4, "1C-1S-1NT-2NT")
        , (Shape 4 3 4 2, "1C-1S-1NT-3C")
        , (Shape 3 4 2 4, "1C-1S-1NT-3D")
        , (Shape 4 2 4 3, "1C-1S-1NT-3H")
        , (Shape 3 3 3 4, "1C-1S-1NT-2D-2H-2S-2NT-3C")
        , (Shape 3 3 4 3, "1C-1S-1NT-2D-2H-2S-2NT-3D")
        , (Shape 3 4 3 3, "1C-1S-1NT-2S-2NT-3C")
        , (Shape 4 3 3 3, "1C-1S-1NT-2S-2NT-3D")
        , (Shape 4 5 1 3, "1C-1H-1S-1NT-2C-2H-2S-2NT-3C-3D")
        , (Shape 4 5 3 1, "1C-1H-1S-1NT-2C-2H-2S-3D")
        , (Shape 5 4 1 3, "1C-1H-1S-1NT-2C-2NT-3C-3D")
        , (Shape 5 4 3 1, "1C-1H-1S-1NT-2C-3D")
        , (Shape 4 4 4 1, "1C-1H-1S-1NT-2C-2D-2H-2NT")
        , (Shape 4 4 5 0, "1C-1H-1S-1NT-2C-2D-2H-3C")
        , (Shape 4 5 4 0, "1C-1H-1S-1NT-2C-2D-2H-3D")
        , (Shape 5 4 4 0, "1C-1H-1S-1NT-2C-2D-2H-3H")
        , (Shape 4 4 1 4, "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3C")
        , (Shape 4 4 0 5, "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3D")
        , (Shape 4 5 0 4, "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3H")
        , (Shape 5 4 0 4, "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3S")
        ]
  traverse_ (\(sh, aucStr) -> do
    let expected = mustBids aucStr
        got = encodeShape idx sh
    assertEq ("encode " ++ formatShape sh) [expected] (map aoBids got)
    assertTrue ("decode " ++ aucStr) (case decodeAuction idx expected of Just _ -> True; Nothing -> False)
    ) cases

  putStrLn ("OK: " ++ show (length (riOutcomes idx)) ++ " terminal auctions, 0 overlaps, trie round-trip verified, 34/34 examples pass.")

main :: IO ()
main = do
  testPrimitives
  testTosrSystem
