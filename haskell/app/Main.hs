module Main (main) where

import System.Environment (getArgs)
import Tosr.Render (generateTrainerHtml)
import Tosr.System (tosrSystem)

main :: IO ()
main = do
  args <- getArgs
  let outPath = case args of
        (p : _) -> p
        []      -> "tosr-trainer.html"
  writeFile outPath (generateTrainerHtml tosrSystem)
  putStrLn ("Wrote compact trie trainer to " ++ outPath)
