--!strict
-- The host chooses a preset, then overrides individual boolean options.
export type Options = {[string]: boolean}
local Rules = {}
Rules.labels = {
    {"noRentInJail", "Quarantined owners collect no rent"},
    {"doubleLaunch", "Exact Launch landing pays twice"},
    {"loungePot", "Levy credits go to Crater Lounge"},
    {"setBonus", "Double base rent on active sets"},
    {"evenBuild", "Build and sell evenly across a set"},
    {"freeRelease", "Waive the 60 cr quarantine fee"},
    {"cheapRecovery", "No mortgage recovery premium"},
}
Rules.defaults = {
    Standard = {
        noRentInJail = true, doubleLaunch = false, loungePot = false,
        setBonus = true, evenBuild = true, freeRelease = false, cheapRecovery = false,
    },
    Long = {
        noRentInJail = false, doubleLaunch = true, loungePot = true,
        setBonus = true, evenBuild = false, freeRelease = true, cheapRecovery = true,
    },
} :: {[string]: Options}

function Rules.read(mode: string, saved: any): Options
    local result = table.clone(Rules.defaults[mode])
    if type(saved) == "table" then
        for key in result do
            if type(saved[key]) == "boolean" then result[key] = saved[key] end
        end
    end
    return result
end
return Rules
