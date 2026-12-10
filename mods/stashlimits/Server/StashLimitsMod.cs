// Stash Limits: bigger Gem and Flask tabs, and bigger stacks in the special tabs.
//
// The Gem and Flask tabs' 500 is their grid (250 x 2 cells, 250 x 4 for two-cell flasks): GameEvents.StashTabGrid gives
// them more rows, which the client is sent with the tab. A slotted tab's cell holds CurrencyItems.CurrencyTab_StackSize
// (Currency, Ultimatum) or 5,000 (the others): GameEvents.StashStackLimit raises it, up to the wire's 65,535.
// Both hooks come with the core patch in core-patch/ (LocalExile 0.7.3-beta has neither).
public sealed record StashLimitsSettings(int GemTabRows, int FlaskTabRows, int StackLimit, bool CurrencyTab);

public sealed class StashLimitsMod : IMod
{
    public void Load(IModContext mod)
    {
        var s = mod.Settings<StashLimitsSettings>();
        byte gemRows = (byte)Math.Clamp(s.GemTabRows, 1, byte.MaxValue);
        byte flaskRows = (byte)Math.Clamp(s.FlaskTabRows, 1, byte.MaxValue);
        ushort stack = (ushort)Math.Clamp(s.StackLimit, 1, ushort.MaxValue);

        // Only ever more rows than the tab has: an item saved in a row a smaller grid lacks would be moved out of the tab.
        GameEvents.StashTabGrid.Add(mod.Manifest.Id, (tab, grid) => tab switch
        {
            StashRules.Gem => (grid.Width, Math.Max(grid.Height, gemRows)),
            StashRules.Flask => (grid.Width, Math.Max(grid.Height, flaskRows)),
            _ => grid,
        });

        GameEvents.StashStackLimit.Add(mod.Manifest.Id, (tab, item, limit) =>
            !s.CurrencyTab && tab is StashRules.Currency or StashRules.Ultimatum ? limit : Math.Max(limit, stack));

        var gem = AccountStash.GridOf(StashRules.Gem);
        var flask = AccountStash.GridOf(StashRules.Flask);
        mod.Log($"Stash Limits: Gem tab {gem.Width} x {gem.Height} ({gem.Width * gem.Height:N0} gems), " +
            $"Flask tab {flask.Width} x {flask.Height} ({flask.Width * (flask.Height / 2):N0} flasks), " +
            $"special tab stacks up to {stack:N0}{(s.CurrencyTab ? "" : " (not the Currency and Ultimatum tabs)")}. " +
            "Re-enter an area to see a tab's new size.");
    }
}
