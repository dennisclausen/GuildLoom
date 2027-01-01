-- The original public profile is still useful for migration, multi-guild
-- and compact chat tests. Fresh installations have no such preset.
return function(config)
    config=config or {}
    config.network="stories-zdf"
    config.channel="GuildLoomStoriesZDF"
    config.label="G‘schichten aus dem Fernsehgarten"
    config.guilds={"stories","ZDF Fernsehgarten"}
    return config
end
