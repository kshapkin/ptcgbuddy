using System;
using System.Collections.Generic;
using System.Linq;

namespace PtcgBuddy.Features.PrizeTracker
{
    internal static class PrizeInference
    {
        internal static string[] RemoveKnownPrize(string[] inferred, string sourceId, int remainingSlots)
        {
            if (string.IsNullOrEmpty(sourceId) || remainingSlots != inferred.Length - 1)
            {
                return null;
            }

            var index = Array.IndexOf(inferred, sourceId);
            if (index < 0)
            {
                return null;
            }

            return inferred.Where((_, i) => i != index).ToArray();
        }

        internal static string[] Infer(
            IReadOnlyDictionary<string, int> deckList,
            IEnumerable<string> accountedCards,
            int prizeCount)
        {
            if (prizeCount <= 0 || deckList.Any(pair => string.IsNullOrEmpty(pair.Key) || pair.Value <= 0))
            {
                return null;
            }

            var remaining = deckList.ToDictionary(pair => pair.Key, pair => pair.Value, StringComparer.Ordinal);
            foreach (var card in accountedCards)
            {
                if (string.IsNullOrEmpty(card) || !remaining.TryGetValue(card, out var copies) || copies == 0)
                {
                    return null;
                }

                remaining[card] = copies - 1;
            }

            if (remaining.Values.Sum() != prizeCount)
            {
                return null;
            }

            return remaining.OrderBy(pair => pair.Key, StringComparer.Ordinal)
                .SelectMany(pair => Enumerable.Repeat(pair.Key, pair.Value)).ToArray();
        }
    }
}
