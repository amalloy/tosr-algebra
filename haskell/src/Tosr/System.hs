-- | Alan & Michael's homebrew TOSR positive responses to a strong 1♣ opening.
--
-- Encoded directly from @michael-tosr-writerup.pdf@ using the combinators in
-- "Tosr.Algebra". Only positive responses (non-1♦) to an uncontested 1♣ opening
-- are in scope.
module Tosr.System
  ( tosrSystem
  ) where

import Data.List (sort, sortBy)
import Data.Ord (Down (..), comparing)
import Tosr.Algebra

-- ---------------------------------------------------------------------------
-- Hand-shape helpers
-- ---------------------------------------------------------------------------

sortedLens :: Shape -> [Int]
sortedLens (Shape s h d c) = sortBy (comparing Down) [s, h, d, c]

isBalanced :: Shape -> Bool
isBalanced sh = sortedLens sh `elem` [[4, 4, 3, 2], [4, 3, 3, 3]]

is3Suited :: Shape -> Bool
is3Suited sh = sortedLens sh `elem` [[4, 4, 4, 1], [5, 4, 4, 0]]

is1SuitedWith :: Suit -> Shape -> Bool
is1SuitedWith suit sh =
  let l = shapeLen sh suit
   in l >= 5 && l <= 7 && all (\s -> s == suit || shapeLen sh s <= 3) [minBound .. maxBound]

is2SuitedPair :: Suit -> Suit -> Shape -> Bool
is2SuitedPair s1 s2 sh =
  let l1 = shapeLen sh s1
      l2 = shapeLen sh s2
   in l1 < 8
        && l2 < 8
        && max l1 l2 >= 5
        && min l1 l2 >= 4
        && all (\s -> s == s1 || s == s2 || shapeLen sh s < 4) [minBound .. maxBound]
        && sortedLens sh /= [7, 4, 1, 1]

isBothMajors3Suiter :: Shape -> Bool
isBothMajors3Suiter sh =
  is3Suited sh && shSpades sh >= 4 && shHearts sh >= 4

isBothMinors3Suiter :: Shape -> Bool
isBothMinors3Suiter sh =
  is3Suited sh && shDiamonds sh >= 4 && shClubs sh >= 4

isReverser :: Suit -> Suit -> Shape -> Bool
isReverser hi lo sh =
  is2SuitedPair hi lo sh && shapeLen sh hi == 4 && shapeLen sh lo >= 5

isNormal2Suiter :: Suit -> Suit -> Shape -> Bool
isNormal2Suiter hi lo sh =
  is2SuitedPair hi lo sh && shapeLen sh hi >= 5 && shapeLen sh lo == 4

isLongLegged :: Suit -> Suit -> Shape -> Bool
isLongLegged s1 s2 sh =
  is2SuitedPair s1 s2 sh && shapeLen sh s1 >= 5 && shapeLen sh s2 >= 5

skipRelay :: RelaySystem -> RelaySystem
skipRelay rs = rs { rsSkipRelay = True }

withShown :: Context -> (Suit -> a) -> a
withShown ctx f =
  case ctxShown ctx of
    (p : _) -> f p
    []      -> error "Expected at least 1 shown suit in Context"

withShown2 :: Context -> (Suit -> Suit -> a) -> a
withShown2 ctx f =
  case ctxShown ctx of
    (p : s : _) -> f p s
    _           -> error "Expected at least 2 shown suits in Context"

withUnshown2 :: Context -> (Suit -> Suit -> a) -> a
withUnshown2 ctx f =
  case unshown ctx of
    (u0 : u1 : _) -> f u0 u1
    _             -> error "Expected at least 2 unshown suits in Context"

withUnshown3 :: Context -> (Suit -> Suit -> Suit -> a) -> a
withUnshown3 ctx f =
  case unshown ctx of
    (u0 : u1 : u2 : _) -> f u0 u1 u2
    _                  -> error "Expected 3 unshown suits in Context"

-- ---------------------------------------------------------------------------
-- Parameterized 1-suiter sub-tree
-- ---------------------------------------------------------------------------

data OneSuiterPat = P5332 | P6331 | P7321 | P7330
  deriving (Eq)

oneSuiterPattern :: OneSuiterPat -> Int -> String -> RelaySystem
oneSuiterPattern pat shortIdx desc =
  tell desc mkPred Nothing [] note (pat == P7330)
  where
    note = if pat == P7321 then "Ambiguous 3-2 vs 2-3 in remaining suits" else ""
    mkPred ctx =
      withShown ctx $ \p ->
        let un     = unshown ctx
            shortS = un !! shortIdx
         in shapePred $ \sh ->
              case pat of
                P5332 ->
                  shapeLen sh p == 5
                    && shapeLen sh shortS == 2
                    && all (\s -> s == shortS || shapeLen sh s == 3) un
                P6331 ->
                  shapeLen sh p == 6
                    && shapeLen sh shortS == 1
                    && all (\s -> s == shortS || shapeLen sh s == 3) un
                P7330 ->
                  shapeLen sh p == 7
                    && shapeLen sh shortS == 0
                    && all (\s -> s == shortS || shapeLen sh s == 3) un
                P7321 ->
                  shapeLen sh p == 7
                    && shapeLen sh shortS == 1
                    && sort [shapeLen sh s | s <- un, s /= shortS] == [2, 3]

oneSuiterExactShapes :: Int -> RelaySystem
oneSuiterExactShapes shortIdx =
  options
    [ oneSuiterPattern P5332 shortIdx "5332"
    , oneSuiterPattern P6331 shortIdx "6331"
    , oneSuiterPattern P7321 shortIdx "7(32)1"
    , oneSuiterPattern P7330 shortIdx "7330"
    ]

oneSuiter6322 :: RelaySystem
oneSuiter6322 =
  options
    [ mk 2 "6322 (low 3-card suit)" True
    , mk 1 "6322 (middle 3-card suit)" False
    , mk 0 "6322 (high 3-card suit)" False
    ]
  where
    mk unIdx desc zc = tell desc (mkPred unIdx) Nothing [] "" zc
    mkPred unIdx ctx =
      withShown ctx $ \p ->
        let un     = unshown ctx
            threeS = un !! unIdx
         in shapePred $ \sh ->
              shapeLen sh p == 6
                && shapeLen sh threeS == 3
                && all (\s -> s == threeS || shapeLen sh s == 2) un

oneSuiterTree :: RelaySystem
oneSuiterTree =
  zoomTo
    ( options
        [ then_ (tell "high shortage or 7222" highShort Nothing ["high_short"] "" False)
                (zoomTo (tell_ "7222" is7222) (oneSuiterExactShapes 0))
        , then_ (tell "middle shortage" midShort Nothing ["mid_short"] "" False)
                (oneSuiterExactShapes 1)
        , then_ (tell "even shortage (6322)" evenShort Nothing ["even"] "" False)
                oneSuiter6322
        ]
    )
    ( skipRelay $
        then_ (tell "low shortage" lowShort Nothing ["low_short"] "" False)
              (oneSuiterExactShapes 2)
    )
  where
    is7222 ctx =
      withShown ctx $ \p ->
        let un = unshown ctx
         in shapePred (\sh -> shapeLen sh p == 7 && all (\s -> shapeLen sh s == 2) un)
    highShort ctx =
      withShown ctx $ \p ->
        withUnshown3 ctx $ \u0 u1 u2 ->
          shapePred $ \sh ->
            is1SuitedWith p sh
              && ( (shapeLen sh u0 < shapeLen sh u1 && shapeLen sh u0 < shapeLen sh u2)
                     || (shapeLen sh p == 7 && all (\s -> shapeLen sh s == 2) [u0, u1, u2])
                 )
    midShort ctx =
      withShown ctx $ \p ->
        withUnshown3 ctx $ \u0 u1 u2 ->
          shapePred $ \sh ->
            is1SuitedWith p sh
              && shapeLen sh u1 < shapeLen sh u0
              && shapeLen sh u1 < shapeLen sh u2
    evenShort ctx =
      withShown ctx $ \p ->
        let un = unshown ctx
         in shapePred $ \sh ->
              is1SuitedWith p sh
                && shapeLen sh p == 6
                && sort (map (shapeLen sh) un) == [2, 2, 3]
    lowShort ctx =
      withShown ctx $ \p ->
        withUnshown3 ctx $ \u0 u1 u2 ->
          shapePred $ \sh ->
            is1SuitedWith p sh
              && shapeLen sh u2 < shapeLen sh u0
              && shapeLen sh u2 < shapeLen sh u1

-- ---------------------------------------------------------------------------
-- Parameterized 2-suiter sub-trees (5+/4 and 5+/5+)
-- ---------------------------------------------------------------------------

twoSuiterExactShapes :: Int -> RelaySystem
twoSuiterExactShapes shortIdx =
  options
    [ pat 5 4 3 1 "5431"
    , pat 6 4 2 1 "6421"
    , pat 6 4 3 0 "6430"
    , pat 7 4 2 0 "7420"
    ]
  where
    pat pLen sLen otherLen shortLen desc =
      tell desc (mkPred pLen sLen otherLen shortLen) Nothing [] "" (pLen == 7)
    mkPred pLen sLen otherLen shortLen ctx =
      withShown2 ctx $ \p sec ->
        let un     = unshown ctx
            shortS = un !! shortIdx
            otherS = un !! (1 - shortIdx)
         in shapePred $ \sh ->
              shapeLen sh p == pLen
                && shapeLen sh sec == sLen
                && shapeLen sh otherS == otherLen
                && shapeLen sh shortS == shortLen

twoSuiterShapeTree :: RelaySystem
twoSuiterShapeTree =
  zoomTo
    ( options
        [ then_ (tell "high shortage" highShort Nothing ["high_short"] "" False)
                (twoSuiterExactShapes 0)
        , tell "even shortage (5422)" even5422 Nothing ["even"] "" False
        ]
    )
    ( skipRelay $
        then_ (tell "low shortage" lowShort Nothing ["low_short"] "" False)
              (twoSuiterExactShapes 1)
    )
  where
    highShort ctx =
      withShown2 ctx $ \p sec ->
        withUnshown2 ctx $ \u0 _ ->
          shapePred $ \sh ->
            shapeLen sh p >= 5
              && shapeLen sh sec == 4
              && shapeLen sh u0 <= 1
              && sortedLens sh /= [7, 4, 1, 1]
    even5422 ctx =
      withShown2 ctx $ \p sec ->
        withUnshown2 ctx $ \u0 u1 ->
          shapePred $ \sh ->
            shapeLen sh p == 5
              && shapeLen sh sec == 4
              && shapeLen sh u0 == 2
              && shapeLen sh u1 == 2
    lowShort ctx =
      withShown2 ctx $ \p sec ->
        withUnshown2 ctx $ \_ u1 ->
          shapePred $ \sh ->
            shapeLen sh p >= 5
              && shapeLen sh sec == 4
              && shapeLen sh u1 <= 1
              && sortedLens sh /= [7, 4, 1, 1]

longLeggedExactShapes :: Int -> RelaySystem
longLeggedExactShapes shortIdx =
  options
    [ pat 5 5 2 1 "5521"
    , pat 5 5 3 0 "5530"
    , pat 6 5 2 0 "6520 (higher suit 6)"
    , pat 5 6 2 0 "5620 (lower suit 6)"
    , pat 6 6 1 0 "6610"
    , pat 7 5 1 0 "7510 (higher suit 7)"
    , pat 5 7 1 0 "5710 (lower suit 7)"
    ]
  where
    pat hiL loL otherL shortL desc =
      tell desc (mkPred hiL loL otherL shortL) Nothing [] "" (hiL == 5 && loL == 7)
    mkPred hiL loL otherL shortL ctx =
      withShown2 ctx $ \s1 s2 ->
        let (hiS, loS) = if s1 > s2 then (s1, s2) else (s2, s1)
            un         = unshown ctx
            shortS     = un !! shortIdx
            otherS     = un !! (1 - shortIdx)
         in shapePred $ \sh ->
              shapeLen sh hiS == hiL
                && shapeLen sh loS == loL
                && shapeLen sh otherS == otherL
                && shapeLen sh shortS == shortL

longLeggedTree :: RelaySystem
longLeggedTree =
  zoomTo
    ( options
        [ then_ (tell "high shortage (0-1)" highShort Nothing ["high_short"] "" False)
                (longLeggedExactShapes 0)
        , then_ (tell "1-1 in unshown suits" even11 Nothing ["even"] "" False)
                ( options
                    [ pat6511 True "6511 (higher suit 6)"
                    , pat6511 False "5611 (lower suit 6)"
                    ]
                )
        ]
    )
    ( skipRelay $
        then_ (tell "low shortage (0-1)" lowShort Nothing ["low_short"] "" False)
              (longLeggedExactShapes 1)
    )
  where
    highShort ctx =
      withShown2 ctx $ \s1 s2 ->
        withUnshown2 ctx $ \u0 u1 ->
          shapePred $ \sh ->
            isLongLegged s1 s2 sh
              && shapeLen sh u0 <= 1
              && not (shapeLen sh u0 == 1 && shapeLen sh u1 == 1)
    even11 ctx =
      withShown2 ctx $ \s1 s2 ->
        withUnshown2 ctx $ \u0 u1 ->
          shapePred $ \sh ->
            isLongLegged s1 s2 sh && shapeLen sh u0 == 1 && shapeLen sh u1 == 1
    lowShort ctx =
      withShown2 ctx $ \s1 s2 ->
        withUnshown2 ctx $ \u0 u1 ->
          shapePred $ \sh ->
            isLongLegged s1 s2 sh
              && shapeLen sh u1 <= 1
              && not (shapeLen sh u0 == 1 && shapeLen sh u1 == 1)
    pat6511 hiLonger desc = tell desc (mk6511 hiLonger) Nothing [] "" (not hiLonger)
    mk6511 hiLonger ctx =
      withShown2 ctx $ \s1 s2 ->
        withUnshown2 ctx $ \u0 u1 ->
          let (hiS, loS) = if s1 > s2 then (s1, s2) else (s2, s1)
              (hiL, loL) = if hiLonger then (6, 5) else (5, 6)
           in shapePred $ \sh ->
                shapeLen sh hiS == hiL
                  && shapeLen sh loS == loL
                  && shapeLen sh u0 == 1
                  && shapeLen sh u1 == 1

twoSuiterTypeTree :: Suit -> Suit -> RelaySystem
twoSuiterTypeTree hi lo =
  zoomTo
    ( options
        [ then_ ( tell ("reverser (5+" ++ suitSymbol lo ++ ", 4" ++ suitSymbol hi ++ ")")
                       (const (shapePred (isReverser hi lo)))
                       (Just (const [lo, hi]))
                       ["2-suiter", "reverser"]
                       ""
                       False
                )
                twoSuiterShapeTree
        , then_ ( tell ("long-legged (5+" ++ suitSymbol hi ++ ", 5+" ++ suitSymbol lo ++ ")")
                       (const (shapePred (isLongLegged hi lo)))
                       (Just (const [hi, lo]))
                       ["2-suiter", "long_legged"]
                       ""
                       False
                )
                longLeggedTree
        ]
    )
    ( skipRelay $
        then_ ( tell ("normal (5+" ++ suitSymbol hi ++ ", 4" ++ suitSymbol lo ++ ")")
                     (const (shapePred (isNormal2Suiter hi lo)))
                     (Just (const [hi, lo]))
                     ["2-suiter", "normal"]
                     ""
                     False
              )
              twoSuiterShapeTree
    )

twoSuiterNoReverserTree :: Suit -> Suit -> RelaySystem
twoSuiterNoReverserTree hi lo =
  zoomTo
    ( then_ ( tell ("long-legged (5+" ++ suitSymbol hi ++ ", 5+" ++ suitSymbol lo ++ ")")
                   (const (shapePred (isLongLegged hi lo)))
                   (Just (const [hi, lo]))
                   ["2-suiter", "long_legged"]
                   ""
                   False
            )
            longLeggedTree
    )
    ( skipRelay $
        then_ ( tell ("normal (5+" ++ suitSymbol hi ++ ", 4" ++ suitSymbol lo ++ ")")
                     (const (shapePred (isNormal2Suiter hi lo)))
                     (Just (const [hi, lo]))
                     ["2-suiter", "normal"]
                     ""
                     False
              )
              twoSuiterShapeTree
    )

-- ---------------------------------------------------------------------------
-- Parameterized 3-suiter sub-tree (4441 and 5440)
-- ---------------------------------------------------------------------------

data FiveSuitChoice = HiShown | LoShown | OtherUnshown

threeSuiterExactShapes :: Int -> RelaySystem
threeSuiterExactShapes shortIdx =
  options
    [ tell_ "4441" mk4441
    , mk5440 HiShown "5440 (higher shown suit 5)" False
    , mk5440 LoShown "5440 (lower shown suit 5)" False
    , mk5440 OtherUnshown "5440 (other unshown suit 5)" True
    ]
  where
    mk4441 ctx =
      let shortS = unshown ctx !! shortIdx
       in shapePred $ \sh ->
            shapeLen sh shortS == 1
              && all (\s -> s == shortS || shapeLen sh s == 4) [minBound .. maxBound]
    mk5440 kind desc zc = tell desc (pred5440 kind) Nothing [] "" zc
    pred5440 kind ctx =
      withShown2 ctx $ \sHi sLo ->
        let un     = unshown ctx
            shortS = un !! shortIdx
            longS  =
              case kind of
                HiShown      -> sHi
                LoShown      -> sLo
                OtherUnshown -> un !! (1 - shortIdx)
         in shapePred $ \sh ->
              shapeLen sh shortS == 0
                && shapeLen sh longS == 5
                && all (\s -> s == shortS || s == longS || shapeLen sh s == 4) [minBound .. maxBound]

threeSuiterTree :: RelaySystem
threeSuiterTree =
  zoomTo
    ( then_ (tell "high shortage (0-1)" (mkShort 0) Nothing ["high_short"] "" False)
            (threeSuiterExactShapes 0)
    )
    ( skipRelay $
        then_ (tell "low shortage (0-1)" (mkShort 1) Nothing ["low_short"] "" False)
              (threeSuiterExactShapes 1)
    )
  where
    mkShort idx ctx =
      let shortS = unshown ctx !! idx
       in shapePred $ \sh ->
            is3Suited sh
              && shapeLen sh shortS <= 1
              && all (\s -> shapeLen sh s >= 4) (ctxShown ctx)

-- ---------------------------------------------------------------------------
-- Balanced CRASH sub-tree (4432 + 4333)
-- ---------------------------------------------------------------------------

is4432SameColor :: Shape -> Bool
is4432SameColor sh =
  sortedLens sh == [4, 4, 3, 2]
    && ( (shSpades sh == 4 && shClubs sh == 4)
           || (shHearts sh == 4 && shDiamonds sh == 4)
       )

is4432SameRank :: Shape -> Bool
is4432SameRank sh =
  sortedLens sh == [4, 4, 3, 2]
    && ( (shSpades sh == 4 && shHearts sh == 4)
           || (shDiamonds sh == 4 && shClubs sh == 4)
       )

is4432SameShape :: Shape -> Bool
is4432SameShape sh =
  sortedLens sh == [4, 4, 3, 2]
    && ( (shSpades sh == 4 && shDiamonds sh == 4)
           || (shHearts sh == 4 && shClubs sh == 4)
       )

showDoubleton :: RelaySystem
showDoubleton =
  options
    [ tell_ "2 spades" (const (shapePred (\sh -> shSpades sh == 2)))
    , tell_ "2 clubs" (const (shapePred (\sh -> shClubs sh == 2)))
    , tell_ "2 diamonds" (const (shapePred (\sh -> shDiamonds sh == 2)))
    , tell "2 hearts" (const (shapePred (\sh -> shHearts sh == 2))) Nothing [] "" True
    ]

balanced4333Minor :: RelaySystem
balanced4333Minor =
  options
    [ tell_ "3334" (const (shapePred (== Shape 3 3 3 4)))
    , tell "3343" (const (shapePred (== Shape 3 3 4 3))) Nothing [] "" True
    ]

balanced4333Major :: RelaySystem
balanced4333Major =
  options
    [ tell_ "3433" (const (shapePred (== Shape 3 4 3 3)))
    , tell "4333" (const (shapePred (== Shape 4 3 3 3))) Nothing [] "" True
    ]

-- ---------------------------------------------------------------------------
-- Complete positive-response TOSR system (1C - non-1D)
-- ---------------------------------------------------------------------------

tosrSystem :: RelaySystem
tosrSystem =
  zoomTo
    ( options
        [ spadesBranch
        , balOrRedsBranch
        , heartsBranch
        , diamondsBranch
        , clubsBranch
        ]
    )
    (twoSuiterTypeTree Diamonds Clubs)
  where
    spadesBranch =
      then_
        ( tell
            "positive with spades"
            ( const $ shapePred $ \sh ->
                is1SuitedWith Spades sh
                  || is2SuitedPair Spades Hearts sh
                  || is2SuitedPair Spades Diamonds sh
                  || is2SuitedPair Spades Clubs sh
                  || isBothMajors3Suiter sh
            )
            (Just (const [Spades]))
            []
            ""
            False
        )
        ( zoomTo
            ( options
                [ then_
                    ( tell
                        "also hearts"
                        (const $ shapePred (\sh -> is2SuitedPair Spades Hearts sh || isBothMajors3Suiter sh))
                        (Just (const [Spades, Hearts]))
                        []
                        ""
                        False
                    )
                    ( zoomTo
                        ( then_
                            ( tell
                                "3-suiter with both majors"
                                (const $ shapePred isBothMajors3Suiter)
                                (Just (const [Spades, Hearts]))
                                ["3-suiter"]
                                ""
                                False
                            )
                            threeSuiterTree
                        )
                        (twoSuiterTypeTree Spades Hearts)
                    )
                , then_
                    ( tell
                        "also diamonds (♠+♦)"
                        (const $ shapePred (is2SuitedPair Spades Diamonds))
                        (Just (const [Spades, Diamonds]))
                        []
                        ""
                        False
                    )
                    (twoSuiterTypeTree Spades Diamonds)
                , then_
                    ( tell
                        "also clubs, not reverser (♠+♣)"
                        (const $ shapePred (\sh -> is2SuitedPair Spades Clubs sh && not (isReverser Spades Clubs sh)))
                        (Just (const [Spades, Clubs]))
                        []
                        ""
                        False
                    )
                    (twoSuiterNoReverserTree Spades Clubs)
                , then_
                    ( tell
                        "reverser (5+♣, 4♠)"
                        (const $ shapePred (isReverser Spades Clubs))
                        (Just (const [Clubs, Spades]))
                        ["2-suiter", "reverser"]
                        ""
                        False
                    )
                    twoSuiterShapeTree
                ]
            )
            ( skipRelay $
                then_
                  ( tell
                      "1-suited spades"
                      (const $ shapePred (is1SuitedWith Spades))
                      (Just (const [Spades]))
                      ["1-suiter"]
                      ""
                      False
                  )
                  oneSuiterTree
            )
        )

    balOrRedsBranch =
      then_
        ( tell_
            "balanced or both reds"
            (const $ shapePred (\sh -> isBalanced sh || is2SuitedPair Hearts Diamonds sh))
        )
        ( zoomTo
            ( options
                [ then_
                    ( tell
                        "both reds (♥+♦)"
                        (const $ shapePred (is2SuitedPair Hearts Diamonds))
                        (Just (const [Hearts, Diamonds]))
                        []
                        ""
                        False
                    )
                    (twoSuiterTypeTree Hearts Diamonds)
                , then_
                    ( tell
                        "4432 same color or 4333 with 4m"
                        (const $ shapePred (\sh -> is4432SameColor sh || sh `elem` [Shape 3 3 4 3, Shape 3 3 3 4]))
                        Nothing
                        ["balanced"]
                        ""
                        False
                    )
                    ( zoomTo
                        ( then_
                            ( tell
                                "4333 with 4m"
                                (const $ shapePred (\sh -> sh `elem` [Shape 3 3 4 3, Shape 3 3 3 4]))
                                Nothing
                                ["balanced", "4333"]
                                ""
                                False
                            )
                            balanced4333Minor
                        )
                        ( skipRelay $
                            then_
                              ( tell
                                  "4432 same color"
                                  (const $ shapePred is4432SameColor)
                                  Nothing
                                  ["balanced", "4432"]
                                  ""
                                  False
                              )
                              showDoubleton
                        )
                    )
                , then_
                    ( tell
                        "4432 same rank"
                        (const $ shapePred is4432SameRank)
                        Nothing
                        ["balanced", "4432"]
                        ""
                        False
                    )
                    showDoubleton
                , then_
                    ( tell
                        "4333 with 4M"
                        (const $ shapePred (\sh -> sh `elem` [Shape 4 3 3 3, Shape 3 4 3 3]))
                        Nothing
                        ["balanced", "4333"]
                        ""
                        False
                    )
                    balanced4333Major
                ]
            )
            ( skipRelay $
                then_
                  ( tell
                      "4432 same shape"
                      (const $ shapePred is4432SameShape)
                      Nothing
                      ["balanced", "4432"]
                      ""
                      False
                  )
                  showDoubleton
            )
        )

    heartsBranch =
      then_
        ( tell
            "positive with hearts"
            (const $ shapePred (\sh -> is1SuitedWith Hearts sh || is2SuitedPair Hearts Clubs sh))
            (Just (const [Hearts]))
            []
            ""
            False
        )
        ( zoomTo
            ( options
                [ then_
                    ( tell
                        "also clubs, not reverser (♥+♣)"
                        (const $ shapePred (\sh -> is2SuitedPair Hearts Clubs sh && not (isReverser Hearts Clubs sh)))
                        (Just (const [Hearts, Clubs]))
                        []
                        ""
                        False
                    )
                    (twoSuiterNoReverserTree Hearts Clubs)
                , then_
                    ( tell
                        "reverser (5+♣, 4♥)"
                        (const $ shapePred (isReverser Hearts Clubs))
                        (Just (const [Clubs, Hearts]))
                        ["2-suiter", "reverser"]
                        ""
                        False
                    )
                    twoSuiterShapeTree
                ]
            )
            ( skipRelay $
                then_
                  ( tell
                      "1-suited hearts"
                      (const $ shapePred (is1SuitedWith Hearts))
                      (Just (const [Hearts]))
                      ["1-suiter"]
                      ""
                      False
                  )
                  oneSuiterTree
            )
        )

    diamondsBranch =
      then_
        ( tell
            "positive with diamonds"
            (const $ shapePred (\sh -> is1SuitedWith Diamonds sh || isBothMinors3Suiter sh))
            (Just (const [Diamonds]))
            []
            ""
            False
        )
        ( zoomTo
            ( then_
                ( tell
                    "3-suiter with both minors"
                    (const $ shapePred isBothMinors3Suiter)
                    (Just (const [Diamonds, Clubs]))
                    ["3-suiter"]
                    ""
                    False
                )
                threeSuiterTree
            )
            ( skipRelay $
                then_
                  ( tell
                      "1-suited diamonds"
                      (const $ shapePred (is1SuitedWith Diamonds))
                      (Just (const [Diamonds]))
                      ["1-suiter"]
                      ""
                      False
                  )
                  oneSuiterTree
            )
        )

    clubsBranch =
      then_
        ( tell
            "1-suited clubs"
            (const $ shapePred (is1SuitedWith Clubs))
            (Just (const [Clubs]))
            ["1-suiter"]
            ""
            False
        )
        oneSuiterTree
