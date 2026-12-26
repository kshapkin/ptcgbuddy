using System;
using System.Collections.Generic;
using System.Linq;
using MatchLogic;
using RainierClientSDK;
using TPCI.Rainier.Match.Cards.Ownership;

namespace PtcgBuddy.Features.PrizeTracker
{
    internal sealed class PrizeTracker
    {
        internal static PrizeTracker Current { get; private set; }

        internal static void Trace(string message) => Plugin.StaticLogger?.LogInfo($"[Inferred Prizes] {message}");

        private readonly MatchManager match;
        private readonly Dictionary<string, int> deckList;
        private string[] inferredPrizes;

        private PrizeTracker(MatchManager match, Dictionary<string, int> deckList)
        {
            this.match = match;
            this.deckList = new Dictionary<string, int>(deckList, StringComparer.Ordinal);
        }

        internal static void Start(MatchManager match, NetworkMatchController.MatchDetails game)
        {
            Current = null;
            var localIndex = NetworkMatchController.isPlayer1 ? 0 : 1;
            if (game?.players == null || localIndex >= game.players.Length)
            {
                Trace("Match start: cannot find the local player in the match details.");
                return;
            }

            var cards = game.players[localIndex]?.deckInfo?.cards;
            var total = cards?.Values.Sum();
            if (total == 60)
            {
                Current = new PrizeTracker(match, cards);
                Trace($"Match start: tracking local deck ({total} cards, {cards.Count} distinct entries).");
            }
            else
            {
                Trace($"Match start: tracker not initialized; expected 60 local deck cards, got {total?.ToString() ?? "no decklist"}.");
            }
        }

        internal static void End(MatchManager match)
        {
            if (Current?.match == match)
            {
                Current = null;
            }
        }

        internal void ObserveSearch(EntitySelection selection)
        {
            var local = match.board.GetPlayer(PlayerID.LOCAL);
            if (local == null || selection.allPrivateStack || selection.forPlayer1 != NetworkMatchController.isPlayer1)
            {
                Trace($"Search skipped: local board present={local != null}, private stack={selection.allPrivateStack}, local selection={selection.forPlayer1 == NetworkMatchController.isPlayer1}.");
                return;
            }

            // The All tab is available even when the search initially filters to eligible cards.
            var options = selection.allOptions;
            var deckPosition = Board.GetBoardPos(PlayerPos.DECK, PlayerID.LOCAL);
            // Count the deck pile itself, not every match entity reporting the deck position.
            var boardState = match.currentMatch?.GetBoardState();
            var deckSize = (deckPosition == BoardPos.Player1Deck ? boardState?.p1Deck : boardState?.p2Deck)?.Count ?? 0;
            Trace($"Search: all options={options?.Count.ToString() ?? "missing"}, deck pile count={deckSize}, valid options={selection.allValidOptions?.Count}, show all by default={selection.showAllOptionsByDefault}.");
            if (options == null)
            {
                Trace("Search skipped: the All tab has no options.");
                return;
            }

            if (deckSize <= 0)
            {
                Trace("Search skipped: the local deck pile is empty.");
                return;
            }

            if (options.Count != deckSize)
            {
                Trace($"Search skipped: All tab option count ({options.Count}) does not match deck pile count ({deckSize}).");
                return;
            }

            var accounted = new List<string>();
            var entityIds = new HashSet<string>(StringComparer.Ordinal);
            foreach (var option in options)
            {
                var id = option.entityID;
                if (option.pos != deckPosition)
                {
                    Trace($"Search skipped: option in {option.pos}, expected {deckPosition}.");
                    return;
                }

                if (string.IsNullOrEmpty(id) || id.StartsWith("PRIVATE", StringComparison.Ordinal) || !entityIds.Add(id))
                {
                    Trace($"Search skipped: option {accounted.Count + 1} has a missing, private, or duplicate entity ID.");
                    return;
                }

                var info = CardInfo.Get(id);
                if (info == null || string.IsNullOrEmpty(info.cardSourceID))
                {
                    Trace($"Search skipped: no card identity available for option {accounted.Count + 1}.");
                    return;
                }

                accounted.Add(info.cardSourceID);
            }

            var prizeCount = CountPrizes(local.prize);
            if (prizeCount <= 0)
            {
                Trace("Search skipped: no occupied local Prize slots.");
                return;
            }

            foreach (var card in match.GetAllPublicCard3Ds())
            {
                if (card == null || card.playerID != PlayerID.LOCAL || !card.IsCardInfoVisibleToLocalPlayer())
                {
                    continue;
                }

                var entity = card.cardInfo?.cardEntity;
                if (entity != null && IsCountedZone(Board.GetPlayerPos(entity.currentGamePos)) &&
                    entityIds.Add(card.entityID))
                {
                    accounted.Add(entity.cardSourceID);
                }
            }

            inferredPrizes = PrizeInference.Infer(deckList, accounted, prizeCount);
            var result = inferredPrizes == null ? "counts did not reconcile" : $"cached {inferredPrizes.Length} inferred cards";
            Trace($"Search result: {result}; deck={deckSize}, known outside deck and Prizes={accounted.Count - deckSize}, occupied Prize slots={prizeCount}, total accounted for={accounted.Count + prizeCount}/60.");
        }

        internal string[] GetPrizes(PrizeController controller)
        {
            if (controller.playerID != PlayerID.LOCAL)
            {
                Trace("Prize inspection: skipping non-local Prize pile.");
                return null;
            }

            if (inferredPrizes == null)
            {
                Trace("Prize inspection: no cached inference.");
                return null;
            }

            var count = CountPrizes(controller);
            Trace($"Prize inspection: cached cards={inferredPrizes.Length}, occupied slots={count}.");
            return inferredPrizes.Length == count ? inferredPrizes : null;
        }

        internal void ObservePrizeRemoval(PrizeController controller, OwnerData data)
        {
            if (controller.playerID != PlayerID.LOCAL || data == null || inferredPrizes == null)
            {
                return;
            }

            var card = data.card;
            var sourceId = card != null && card.IsCardInfoVisibleToLocalPlayer() ? card.cardSourceID : null;
            var remainingSlots = CountPrizes(controller);
            var updated = PrizeInference.RemoveKnownPrize(inferredPrizes, sourceId, remainingSlots);
            if (updated == null)
            {
                Invalidate(controller, $"Prize removal could not be reconciled; identity available={!string.IsNullOrEmpty(sourceId)}, cached cards={inferredPrizes.Length}, occupied slots={remainingSlots}");
                return;
            }

            inferredPrizes = updated.Length > 0 ? updated : null;
            Trace($"Cache updated after taking a Prize: {updated.Length} inferred cards remain.");
        }

        internal void Invalidate(PrizeController controller, string source)
        {
            if (controller.playerID == PlayerID.LOCAL)
            {
                if (inferredPrizes != null)
                {
                    Trace($"Cache cleared: local Prize pile changed ({source}).");
                }

                inferredPrizes = null;
            }
        }

        private static int CountPrizes(PrizeController controller) => controller.SlottedPrizes.Count(card => card != null);

        private static bool IsCountedZone(PlayerPos zone)
        {
            switch (zone)
            {
                case PlayerPos.HAND:
                case PlayerPos.ACTIVE:
                case PlayerPos.BENCH:
                case PlayerPos.DISCARD:
                case PlayerPos.LOSTZONE:
                case PlayerPos.STADIUM:
                case PlayerPos.PENDING:
                    return true;
                default:
                    return false;
            }
        }
    }
}
