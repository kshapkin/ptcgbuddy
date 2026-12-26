using BepInEx;
using BepInEx.Logging;
using HarmonyLib;

namespace PtcgBuddy
{
    [BepInPlugin("com.ptcgbuddy.plugin", "PtcgBuddy", "0.1.0")]
    public sealed class Plugin : BaseUnityPlugin
    {
        public static ManualLogSource StaticLogger { get; private set; }

        private void Awake()
        {
            StaticLogger = Logger;
            Logger.LogInfo("PtcgBuddy initialized.");

            var harmony = new Harmony("com.ptcgbuddy.plugin");
            harmony.PatchAll(typeof(Plugin).Assembly);
            Logger.LogInfo("Harmony patches applied with PatchAll.");
        }
    }
}
