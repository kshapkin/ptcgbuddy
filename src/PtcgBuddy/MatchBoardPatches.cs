using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using HarmonyLib;
using MatchLogic;
using PtcgBuddy.Features.PrizeTracker;
using TPCI.Rainier.Match.Cards.Ownership;

namespace PtcgBuddy
{
    [HarmonyPatch(typeof(MatchManager), "SendMatchStartTelemetry")]
    internal static class PrizeTrackerStartPatch
    {
        private static void Prefix(MatchManager __instance, NetworkMatchController.MatchDetails game) =>
            PrizeTracker.Start(__instance, game);
    }

    [HarmonyPatch(typeof(MatchManager), nameof(MatchManager.CleanupMatch))]
    internal static class PrizeTrackerEndPatch
    {
        private static void Prefix(MatchManager __instance) => PrizeTracker.End(__instance);
    }

    [HarmonyPatch(typeof(PlayerSelectionOverlay), nameof(PlayerSelectionOverlay.OpenWithSelectionRequest))]
    internal static class PrizeTrackerSearchPatch
    {
        private static void Postfix(PlayerSelectionOverlay __instance, PlayerSelection playerSelection)
        {
            if (__instance is CardSelectionOverlay && playerSelection.variableSelection is EntitySelection selection)
            {
                PrizeTracker.Trace("Card selection opened.");
                var tracker = PrizeTracker.Current;
                if (tracker == null)
                {
                    PrizeTracker.Trace("Search skipped: match tracker was not initialized.");
                    return;
                }

                tracker.ObserveSearch(selection);
            }
        }
    }

    [HarmonyPatch]
    internal static class PrizeTrackerInvalidationPatches
    {
        private static IEnumerable<MethodBase> TargetMethods()
        {
            yield return AccessTools.DeclaredMethod(typeof(PrizeController), "AddGainedCardToLocalRegistry");
            yield return AccessTools.DeclaredMethod(typeof(PrizeController), nameof(PrizeController.ClearPrizes));
        }

        private static void Postfix(PrizeController __instance, MethodBase __originalMethod) =>
            PrizeTracker.Current?.Invalidate(__instance, __originalMethod.Name);
    }

    [HarmonyPatch(typeof(PrizeController), "RemoveCardFromSlot")]
    internal static class PrizeTrackerRemovalPatch
    {
        private static void Postfix(PrizeController __instance, OwnerData data) =>
            PrizeTracker.Current?.ObservePrizeRemoval(__instance, data);
    }

    [HarmonyPatch(typeof(PrizeController), nameof(PrizeController.OpenPrizeViewWindow))]
    internal static class PrizeControllerPatches
    {
        // Only decorate the drawer built synchronously by the normal Prize inspection action.
        [ThreadStatic]
        internal static string[] InspectionPrizes;

        private static void Prefix(PrizeController __instance, out string[] __state)
        {
            __state = InspectionPrizes;
            var tracker = PrizeTracker.Current;
            PrizeTracker.Trace($"Prize pile opened: player={__instance.playerID}, tracker initialized={tracker != null}.");
            InspectionPrizes = tracker?.GetPrizes(__instance);
            if (InspectionPrizes != null)
            {
                PrizeTracker.Trace("Prize inspection: cache accepted; waiting for landscape drawer setup.");
            }
        }

        private static void Finalizer(string[] __state) => InspectionPrizes = __state;
    }

    [HarmonyPatch(typeof(ModalDrawerBuilder), nameof(ModalDrawerBuilder.SetupModalDrawer),
        typeof(ModalContainerSetupData), typeof(IEnumerable<ModalDrawerOption.ModalOptionSetupData>))]
    internal static class InferredPrizeDrawerPatch
    {
        private static void Prefix(ModalContainerSetupData drawerSetupData,
            ref IEnumerable<ModalDrawerOption.ModalOptionSetupData> contentSetupData,
            ModalDrawerOption[] ___optionPrefabs, ModalDrawerOptionMap ___optionPrefabMap)
        {
            var cards = PrizeControllerPatches.InspectionPrizes;
            if (cards == null)
            {
                return;
            }

            if (!(drawerSetupData is HorizontalDrawerSetupData) || contentSetupData == null)
            {
                PrizeTracker.Trace($"Drawer skipped: setup type={drawerSetupData?.GetType().Name ?? "none"}, content present={contentSetupData != null}.");
                return;
            }

            var options = contentSetupData.ToList();
            if (!options.OfType<CardDisplayGridModalOption.CardDisplayGridSetupData>()
                .Any(grid => grid.ShowSlotIndices && !grid.FaceUp))
            {
                PrizeTracker.Trace("Drawer skipped: no face-down grid with numbered Prize slots.");
                return;
            }

            var heading = new SimpleMessageModalOption.SimpleMessageSetupData("Inferred Prizes (order unknown)",
                SimpleMessageModalOption.SimpleMessageSetupData.MessageValueType.RawText);
            var inferredGrid = new CardGridUIModalOption.CardGridUISetupData(cards);
            var hasHeading = HasOption(heading.EntryType(), ___optionPrefabs, ___optionPrefabMap);
            var hasGrid = HasOption(inferredGrid.EntryType(), ___optionPrefabs, ___optionPrefabMap);
            if (!hasHeading || !hasGrid)
            {
                PrizeTracker.Trace($"Drawer skipped: heading prefab available={hasHeading}, card art grid prefab available={hasGrid}.");
                return;
            }

            options.Add(heading);
            options.Add(inferredGrid);
            contentSetupData = options;
            PrizeTracker.Trace($"Drawer setup: added heading and card art grid for {cards.Length} inferred cards.");
        }

        private static bool HasOption(ModalDrawerEntryType type, ModalDrawerOption[] prefabs, ModalDrawerOptionMap map)
        {
            if (map == null || (map.TryGetValue(type, out var mapped) && mapped != null))
            {
                return map != null;
            }

            var index = (int)type;
            return prefabs != null && index >= 0 && index < prefabs.Length && prefabs[index] != null;
        }
    }
}
