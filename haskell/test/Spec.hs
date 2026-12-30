module Main (main) where

import Control.Monad (unless, when)
import Data.List (sort, sortBy)
import qualified Data.Map.Strict as Map
import Data.Ord (Down (..), comparing)
import qualified Data.Set as Set
import System.Exit (exitFailure)
import Tosr.Algebra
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
sortedLens (s, h, d, c) = sortBy (comparing Down) [s, h, d, c]

testAlgebraLaws :: IO ()
testAlgebraLaws = do
  assertEq "universe size" 560 (Set.size universe)

  let a = hasRange (atLeast 5) Spades
      b = hasRange (atMost 2) Hearts
      c = hasRange (exactly 3) Diamonds

  -- Knowledge Boolean algebra laws
  assertEq "knowledge/commutative" (combine a b) (combine b a)
  assertEq "knowledge/associative" (combine (combine a b) c) (combine a (combine b c))
  assertEq "knowledge/clueless" (combine a clueless) a
  assertEq "knowledge/impossible" (combine a impossible) impossible
  assertEq "knowledge/redundant" (combine a a) a
  assertEq "knowledge/either/commutative" (eitherK a b) (eitherK b a)
  assertEq "knowledge/either/associative" (eitherK (eitherK a b) c) (eitherK a (eitherK b c))
  assertEq "knowledge/either/impossible" (eitherK a impossible) a
  assertEq "knowledge/either/clueless" (eitherK a clueless) clueless
  assertEq "knowledge/either/redundant" (eitherK a a) a
  assertEq "knowledge/deny/involution" (deny (deny a)) a
  assertEq "knowledge/deny/complement-and" (combine a (deny a)) impossible
  assertEq "knowledge/deny/complement-or" (eitherK a (deny a)) clueless
  assertEq "knowledge/demorgan/combine" (deny (combine a b)) (eitherK (deny a) (deny b))
  assertEq "knowledge/demorgan/either" (deny (eitherK a b)) (combine (deny a) (deny b))
  assertEq "knowledge/distributive" (combine a (eitherK b c)) (eitherK (combine a b) (combine a c))

  -- Range laws
  let samples = [unlimited, invalidRange, exactly 3, exactly 5, atLeast 4, atMost 4]
  mapM_ (\r -> do
    assertEq "tighten/redundant" r (tighten r r)
    assertEq "tighten/invalid" invalidRange (tighten r invalidRange)
    assertEq "tighten/unlimited" r (tighten r unlimited)
    mapM_ (\s -> do
      assertEq "tighten/commutative" (tighten r s) (tighten s r)
      mapM_ (\t -> assertEq "tighten/associative" (tighten r (tighten s t)) (tighten (tighten r s) t)) samples
      ) samples
    ) samples

  assertEq "tighten/exactly/invalid" invalidRange (tighten (exactly 3) (exactly 4))
  assertEq "tighten/atLeast/atMost/invalid" invalidRange (tighten (atLeast 5) (atMost 4))
  assertEq "tighten/atLeast/atMost/exactly" (exactly 4) (tighten (atLeast 4) (atMost 4))

  -- Relay skipping laws
  assertEq "relay/skip-3nt" (Bid 4 C) (nextRelay (Bid 3 S))
  assertEq "relay/skip-6nt" (Bid 7 C) (nextRelay (Bid 6 S))
  mapM_ (\i -> let b = bidFromIndex i in assertTrue "relay/monotonic" (nextRelay b > b)) [0 .. 33]

testTosrSystem :: IO ()
testTosrSystem = do
  let idx = buildIndex tosrSystem
      overlaps = overlappingShapes idx
  when (not (Map.null overlaps)) $ do
    putStrLn ("FAIL: overlapping shapes: " ++ show (take 10 (Map.toList overlaps)))
    exitFailure

  let unrep = Set.toList (unrepresentableShapes idx)
      unexpected = filter (\sh -> maximum (sortedLens sh) < 8 && sortedLens sh `notElem` [[7, 4, 1, 1], [7, 6, 0, 0]]) unrep
  assertEq "unrepresentable only 8+/7411/7600" [] unexpected

  let amb = ambiguousOutcomes idx
  assertEq "ambiguous count" 12 (length amb)
  mapM_ (\o -> do
    let pats = Set.fromList (map sortedLens (Set.toList (unKnowledge (ctxKnowledge (aoContext o)))))
    assertEq ("ambiguous pattern " ++ formatAuction (aoBids o)) (Set.singleton [7, 3, 2, 1]) pats
    ) amb

  -- Trie round-trip law
  let expectedFlat =
        sort
          [ (aoBids o, aoLabels o, sort (Set.toList (unKnowledge (ctxKnowledge (aoContext o)))), aoNote o, aoZoomControls o)
          | o <- riOutcomes idx
          ]
      actualFlat = sort (flattenTrie (buildTrie tosrSystem))
  assertEq "trie/roundtrip" expectedFlat actualFlat

  -- All 34 example auctions from michael-tosr-writerup.pdf
  let cases =
        [ ((5, 2, 3, 3), "1C-1H-1S-2S-2NT-3D")
        , ((5, 3, 2, 3), "1C-1H-1S-2NT-3C-3D")
        , ((5, 3, 3, 2), "1C-1H-1S-3D")
        , ((2, 5, 3, 3), "1C-1NT-2C-2S-2NT-3D")
        , ((3, 5, 2, 3), "1C-1NT-2C-2NT-3C-3D")
        , ((3, 5, 3, 2), "1C-1NT-2C-3D")
        , ((6, 1, 3, 3), "1C-1H-1S-2S-2NT-3H")
        , ((6, 3, 1, 3), "1C-1H-1S-2NT-3C-3H")
        , ((6, 3, 3, 1), "1C-1H-1S-3H")
        , ((6, 2, 2, 3), "1C-1H-1S-3C-3D-3H")
        , ((6, 2, 3, 2), "1C-1H-1S-3C-3D-3S")
        , ((6, 3, 2, 2), "1C-1H-1S-3C-3D-3NT")
        , ((2, 4, 4, 3), "1C-1S-1NT-2D-2H-2NT")
        , ((2, 3, 4, 4), "1C-1S-1NT-2H-2S-2NT")
        , ((2, 4, 3, 4), "1C-1S-1NT-2NT")
        , ((4, 3, 4, 2), "1C-1S-1NT-3C")
        , ((3, 4, 2, 4), "1C-1S-1NT-3D")
        , ((4, 2, 4, 3), "1C-1S-1NT-3H")
        , ((3, 3, 3, 4), "1C-1S-1NT-2D-2H-2S-2NT-3C")
        , ((3, 3, 4, 3), "1C-1S-1NT-2D-2H-2S-2NT-3D")
        , ((3, 4, 3, 3), "1C-1S-1NT-2S-2NT-3C")
        , ((4, 3, 3, 3), "1C-1S-1NT-2S-2NT-3D")
        , ((4, 5, 1, 3), "1C-1H-1S-1NT-2C-2H-2S-2NT-3C-3D")
        , ((4, 5, 3, 1), "1C-1H-1S-1NT-2C-2H-2S-3D")
        , ((5, 4, 1, 3), "1C-1H-1S-1NT-2C-2NT-3C-3D")
        , ((5, 4, 3, 1), "1C-1H-1S-1NT-2C-3D")
        , ((4, 4, 4, 1), "1C-1H-1S-1NT-2C-2D-2H-2NT")
        , ((5, 4, 4, 0), "1C-1H-1S-1NT-2C-2D-2H-3C")
        , ((4, 5, 4, 0), "1C-1H-1S-1NT-2C-2D-2H-3D")
        , ((4, 4, 5, 0), "1C-1H-1S-1NT-2C-2D-2H-3H")
        , ((4, 4, 1, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3C")
        , ((5, 4, 0, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3D")
        , ((4, 5, 0, 4), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3H")
        , ((4, 4, 0, 5), "1C-1H-1S-1NT-2C-2D-2H-2S-2NT-3S")
        ]
  mapM_ (\(sh, aucStr) -> do
    let expected = mustBids aucStr
        got = encodeShape idx sh
    assertEq ("encode " ++ formatShape sh) [expected] (map aoBids got)
    assertTrue ("decode " ++ aucStr) (case decodeAuction idx expected of Just _ -> True; Nothing -> False)
    ) cases

  putStrLn ("OK: " ++ show (length (riOutcomes idx)) ++ " terminal auctions, 0 overlaps, trie round-trip verified, 34/34 examples pass.")

main :: IO ()
main = do
  testAlgebraLaws
  testTosrSystem
