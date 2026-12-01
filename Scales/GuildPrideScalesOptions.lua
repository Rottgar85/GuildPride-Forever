-- Scales-Optionen: kein eigenes Fenster mehr. Die Schalter stehen in den GuildPride-Einstellungen
-- unter „Komfort“ (Core/GuildPrideSettingsUI.lua, Schlüssel scales…); hier nur der Weg dorthin.
local ADDON, GP = ...
-- Scales läuft in GuildPride in einem eigenen Unter-Namensraum (GP.Scales)
GP.Scales = GP.Scales or {}
local ns = GP.Scales
local O = {}
ns.Options = O

function O.Toggle()
  if not GP.OpenTab or not GP.SettingsPage then return end
  GP.OpenTab(GP.SettingsPage)
  for _, o in ipairs(GP.SettingOptions or {}) do
    if o.key == "scalesTooltip" then
      if GP.ShowSetting and (not GP.SettingVisible or GP.SettingVisible(o)) then GP.ShowSetting(o) end
      return
    end
  end
end
