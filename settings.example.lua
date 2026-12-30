-- Copy this before tracker.lua. Keep writeToken private; do not commit it.
getgenv().DuyDuyTrackerConfig={
    url="https://ps99.duyvip453.workers.dev",
    writeToken="PASTE_HOSTING_WRITE_TOKEN_HERE",
    intervalSeconds=180, -- 60 / 120 / 180; testing may use 1 or 2.
    send={
        Pet={enabled=true,rules={
            {class="Exclusive",name="Huge",rarities="all"},
            {class="Exclusive",name="Titanic",rarities="all"},
            {class="Exclusive",name="Gargantuan",rarities="all"},
            -- Exact pet example:
            -- {class="Pet",name="Huge Cat",rarities={"Rainbow","Shiny Rainbow"}},
        }},
        Potion={enabled=false,rules={
            -- {class="Potion",name="all",level="all"},
            -- {class="Potion",name="Coins Potion",level={2,3}},
        }},
        Enchant={enabled=false,rules={
            -- {class="Enchant",name="all",level="all"},
        }},
        Item={enabled=false,rules={
            -- Class is the actual Save.Inventory class, e.g. Misc, Lootbox.
            -- {class="Misc",name="all",level="all"},
            -- {class="all",name="all",level="all"},
        }},
    },
}
