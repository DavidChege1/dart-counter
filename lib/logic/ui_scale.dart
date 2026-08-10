/// A rough shrink factor for score UI elements (player tiles, quick-score
/// buttons) as more players join, so the screen stays compact and usable
/// without needing to scroll as much.
double scaleForPlayerCount(int playerCount) {
  if (playerCount <= 2) return 1.0;
  if (playerCount <= 4) return 0.85;
  if (playerCount <= 6) return 0.72;
  return 0.6;
}
