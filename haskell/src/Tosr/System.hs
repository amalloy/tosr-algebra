-- | Alan & Michael's homebrew TOSR positive responses to a strong 1♣ opening.
--
-- Encoded directly from @michael-tosr-writerup.pdf@ using the high-level
-- combinators in "Tosr.Relay". Only positive responses (non-1♦) to an
-- uncontested 1♣ opening are in scope.
module Tosr.System
  ( tosrSystem
  ) where

import Data.Set (Set)
import Tosr.Relay

-- ---------------------------------------------------------------------------
-- Parameterized 1-suiter sub-tree
-- ---------------------------------------------------------------------------

oneSuiterExactShapes :: SuitPos -> RelaySystem
oneSuiterExactShapes shortPos =
  options
    [ tell "5332"   (oneSuiterExact 5 2 shortPos)
    , tell "6331"   (oneSuiterExact 6 1 shortPos)
    , withNote "Ambiguous 3-2 vs 2-3 in remaining suits" $
        tell "7(32)1" (oneSuiter7321 shortPos)
    , zoomsControls $
        tell "7330"   (oneSuiterExact 7 0 shortPos)
    ]

oneSuiter6322Tree :: RelaySystem
oneSuiter6322Tree =
  options
    [ tell "6322 (low 3-card suit)"    (oneSuiter6322 Low)
    , tell "6322 (middle 3-card suit)" (oneSuiter6322 Middle)
    , zoomsControls $ tell "6322 (high 3-card suit)" (oneSuiter6322 High)
    ]

oneSuiterTree :: RelaySystem
oneSuiterTree =
  optionsZooming
    [ tell "high shortage or 7222" (oneSuiterShortage True High)
        `then_` optionsZooming
          [ tell "7222" oneSuiter7222
          , oneSuiterExactShapes High
          ]
    , tell "middle shortage" (oneSuiterShortage False Middle)
        `then_` oneSuiterExactShapes Middle
    , tell "even shortage (6322)" oneSuiterEven
        `then_` oneSuiter6322Tree
    , tell "low shortage" (oneSuiterShortage False Low)
        `then_` oneSuiterExactShapes Low
    ]

-- ---------------------------------------------------------------------------
-- Parameterized 2-suiter sub-trees (short-legged 5+/4 and long-legged 5+/5+)
-- ---------------------------------------------------------------------------

shortLeggedExactShapes :: SuitPos -> RelaySystem
shortLeggedExactShapes shortPos =
  options
    [ tell "5431" (shortLeggedExact 5 4 3 1 shortPos)
    , tell "6421" (shortLeggedExact 6 4 2 1 shortPos)
    , tell "6430" (shortLeggedExact 6 4 3 0 shortPos)
    , zoomsControls $
        tell "7420" (shortLeggedExact 7 4 2 0 shortPos)
    ]

shortLeggedTree :: RelaySystem
shortLeggedTree =
  optionsZooming
    [ tell "high shortage" (shortLeggedShortage High)
        `then_` shortLeggedExactShapes High
    , tell "even shortage (5422)" shortLeggedEven
    , tell "low shortage" (shortLeggedShortage Low)
        `then_` shortLeggedExactShapes Low
    ]

longLeggedExactShapes :: SuitPos -> RelaySystem
longLeggedExactShapes shortPos =
  options
    [ tell "5521" (longLeggedExact 5 5 2 1 shortPos)
    , tell "5530" (longLeggedExact 5 5 3 0 shortPos)
    , tell "5620 (lower suit 6)"  (longLeggedExact 5 6 2 0 shortPos)
    , zoomsControls $
        tell "6520 (higher suit 6)" (longLeggedExact 6 5 2 0 shortPos)
    ]

longLeggedTree :: RelaySystem
longLeggedTree =
  optionsZooming
    [ tell "high shortage (0-1)" (longLeggedShortage High)
        `then_` longLeggedExactShapes High
    , tell "1-1 in unshown suits" longLeggedEven11
        `then_` options
          [ tell "6511 (higher suit 6)" (longLegged6511 High)
          , zoomsControls $
              tell "5611 (lower suit 6)" (longLegged6511 Low)
          ]
    , tell "low shortage (0-1)" (longLeggedShortage Low)
        `then_` longLeggedExactShapes Low
    ]

twoSuiterTypeTree :: Suit -> Suit -> RelaySystem
twoSuiterTypeTree hi lo =
  optionsZooming
    [ settingShown [lo, hi] (tellShapes ("reverser (5+" ++ suitSymbol lo ++ ", 4" ++ suitSymbol hi ++ ")") (reverserShapes hi lo))
        `then_` shortLeggedTree
    , settingShown [hi, lo] (tellShapes ("long-legged (5+" ++ suitSymbol hi ++ ", 5+" ++ suitSymbol lo ++ ")") (longLeggedShapes hi lo))
        `then_` longLeggedTree
    , settingShown [hi, lo] (tellShapes ("normal (5+" ++ suitSymbol hi ++ ", 4" ++ suitSymbol lo ++ ")") (normalTwoSuiterShapes hi lo))
        `then_` shortLeggedTree
    ]

twoSuiterNoReverserTree :: Suit -> Suit -> RelaySystem
twoSuiterNoReverserTree hi lo =
  optionsZooming
    [ settingShown [hi, lo] (tellShapes ("long-legged (5+" ++ suitSymbol hi ++ ", 5+" ++ suitSymbol lo ++ ")") (longLeggedShapes hi lo))
        `then_` longLeggedTree
    , settingShown [hi, lo] (tellShapes ("normal (5+" ++ suitSymbol hi ++ ", 4" ++ suitSymbol lo ++ ")") (normalTwoSuiterShapes hi lo))
        `then_` shortLeggedTree
    ]

-- ---------------------------------------------------------------------------
-- Parameterized 3-suiter sub-tree (4441 and 5440)
-- ---------------------------------------------------------------------------

threeSuiterExactShapes :: SuitPos -> RelaySystem
threeSuiterExactShapes shortPos =
  options
    [ tell "4441" (threeSuiter4441 shortPos)
    , tell "5440 (lowest suit 5)"  (threeSuiter5440 shortPos Low)
    , tell "5440 (middle suit 5)"  (threeSuiter5440 shortPos Middle)
    , zoomsControls $
        tell "5440 (highest suit 5)" (threeSuiter5440 shortPos High)
    ]

threeSuiterTree :: RelaySystem
threeSuiterTree =
  optionsZooming
    [ tell "high shortage (0-1)" (threeSuiterShortage High)
        `then_` threeSuiterExactShapes High
    , tell "low shortage (0-1)" (threeSuiterShortage Low)
        `then_` threeSuiterExactShapes Low
    ]

-- ---------------------------------------------------------------------------
-- Balanced CRASH sub-tree (4432 + 4333)
-- ---------------------------------------------------------------------------

is4432SameColor, is4432SameRank, is4432SameShape :: Set Shape
is4432SameColor = is4432Sharing SameColor
is4432SameRank  = is4432Sharing SameRank
is4432SameShape = is4432Sharing SameShape

showDoubleton :: RelaySystem
showDoubleton =
  options
    [ tellShapes "2 spades"   (hasSuitLength Spades 2)
    , tellShapes "2 clubs"    (hasSuitLength Clubs 2)
    , tellShapes "2 diamonds" (hasSuitLength Diamonds 2)
    , zoomsControls $
        tellShapes "2 hearts" (hasSuitLength Hearts 2)
    ]

balanced4333Minor :: RelaySystem
balanced4333Minor =
  options
    [ tellShapes "3334" (exactShape 3 3 3 4)
    , zoomsControls $
        tellShapes "3343" (exactShape 3 3 4 3)
    ]

balanced4333Major :: RelaySystem
balanced4333Major =
  options
    [ tellShapes "3433" (exactShape 3 4 3 3)
    , zoomsControls $
        tellShapes "4333" (exactShape 4 3 3 3)
    ]

-- ---------------------------------------------------------------------------
-- Complete positive-response TOSR system (1C - non-1D)
-- ---------------------------------------------------------------------------

tosrSystem :: RelaySystem
tosrSystem =
  optionsZooming
    [ spadesBranch
    , balOrRedsBranch
    , heartsBranch
    , diamondsBranch
    , clubsBranch
    , twoSuiterTypeTree Diamonds Clubs
    ]
  where
    spadesBranch =
      settingShown [Spades]
        ( tellShapes "positive with spades" $
            anyOf
              [ oneSuitedShapes Spades
              , twoSuitedShapes Spades Hearts
              , twoSuitedShapes Spades Diamonds
              , twoSuitedShapes Spades Clubs
              , threeSuitedWithShapes Spades Hearts
              ]
        )
        `then_` optionsZooming
          [ settingShown [Spades, Hearts]
              ( tellShapes "also hearts" $
                  anyOf [twoSuitedShapes Spades Hearts, threeSuitedWithShapes Spades Hearts]
              )
              `then_` optionsZooming
                [ settingShown [Spades, Hearts]
                    (tellShapes "3-suiter with both majors" (threeSuitedWithShapes Spades Hearts))
                    `then_` threeSuiterTree
                , twoSuiterTypeTree Spades Hearts
                ]
          , settingShown [Spades, Diamonds]
              (tellShapes "also diamonds (♠+♦)" (twoSuitedShapes Spades Diamonds))
              `then_` twoSuiterTypeTree Spades Diamonds
          , settingShown [Spades, Clubs]
              (tellShapes "also clubs, not reverser (♠+♣)" (anyOf [longLeggedShapes Spades Clubs, normalTwoSuiterShapes Spades Clubs]))
              `then_` twoSuiterNoReverserTree Spades Clubs
          , settingShown [Clubs, Spades]
              (tellShapes "reverser (5+♣, 4♠)" (reverserShapes Spades Clubs))
              `then_` shortLeggedTree
          , settingShown [Spades]
              (tellShapes "1-suited spades" (oneSuitedShapes Spades))
              `then_` oneSuiterTree
          ]

    balOrRedsBranch =
      tellShapes "balanced or both reds"
        (anyOf [balancedShapes, twoSuitedShapes Hearts Diamonds])
        `then_` optionsZooming
          [ settingShown [Hearts, Diamonds]
              (tellShapes "both reds (♥+♦)" (twoSuitedShapes Hearts Diamonds))
              `then_` twoSuiterTypeTree Hearts Diamonds
          , tellShapes "4432 same color or 4333 with 4m"
              (anyOf [is4432SameColor, exactShape 3 3 4 3, exactShape 3 3 3 4])
              `then_` optionsZooming
                [ tellShapes "4333 with 4m" (anyOf [exactShape 3 3 4 3, exactShape 3 3 3 4])
                    `then_` balanced4333Minor
                , tellShapes "4432 same color" is4432SameColor
                    `then_` showDoubleton
                ]
          , tellShapes "4432 same rank" is4432SameRank
              `then_` showDoubleton
          , tellShapes "4333 with 4M" (anyOf [exactShape 4 3 3 3, exactShape 3 4 3 3])
              `then_` balanced4333Major
          , tellShapes "4432 same shape" is4432SameShape
              `then_` showDoubleton
          ]

    heartsBranch =
      settingShown [Hearts]
        ( tellShapes "positive with hearts" $
            anyOf [oneSuitedShapes Hearts, twoSuitedShapes Hearts Clubs]
        )
        `then_` optionsZooming
          [ settingShown [Hearts, Clubs]
              (tellShapes "also clubs, not reverser (♥+♣)" (anyOf [longLeggedShapes Hearts Clubs, normalTwoSuiterShapes Hearts Clubs]))
              `then_` twoSuiterNoReverserTree Hearts Clubs
          , settingShown [Clubs, Hearts]
              (tellShapes "reverser (5+♣, 4♥)" (reverserShapes Hearts Clubs))
              `then_` shortLeggedTree
          , settingShown [Hearts]
              (tellShapes "1-suited hearts" (oneSuitedShapes Hearts))
              `then_` oneSuiterTree
          ]

    diamondsBranch =
      settingShown [Diamonds]
        ( tellShapes "positive with diamonds" $
            anyOf [oneSuitedShapes Diamonds, threeSuitedWithShapes Diamonds Clubs]
        )
        `then_` optionsZooming
          [ settingShown [Diamonds, Clubs]
              (tellShapes "3-suiter with both minors" (threeSuitedWithShapes Diamonds Clubs))
              `then_` threeSuiterTree
          , settingShown [Diamonds]
              (tellShapes "1-suited diamonds" (oneSuitedShapes Diamonds))
              `then_` oneSuiterTree
          ]

    clubsBranch =
      settingShown [Clubs]
        (tellShapes "1-suited clubs" (oneSuitedShapes Clubs))
        `then_` oneSuiterTree
