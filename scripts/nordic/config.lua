return {
    replaceNativeHud=true,
    navigationAtlas=true,
    replaceInventory=true,
    replaceMagic=true,
    replaceJournal=true,
    questNotifications=true,
    interactionPrompts=true,
    ambientSubtitles=true,
    -- nil = translated stock Space label. Use 'E' if you rebound Activate to E, '' to hide key hint.
    activationKeyLabel=nil,
    activationRange=nil, -- iMaxActivateDist GMST, or numeric override for the hint only
    subtitleRange=1500, -- game units
    yawSign=-1, -- Switch to 1 if compass turns the wrong way in your build.
    yawOffset=0,
    scale=1,
    locationRange=45000, -- game units, not meters
    maxLocations=4,
    -- Explicit quest-to-cell mappings. Morrowind has no universal quest target coordinates.
    quests={{id='a1_1_findspymaster',minStage=1,maxStage=11,cellNames={'Balmora','Балмора'}}},
}
