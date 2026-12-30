-- +goose Up
-- Names for the modifier hashes in definitions.activity_modifier. Bungie removes retired modifiers from the
-- manifest, so they are kept here. There is deliberately no foreign key from activity_modifier: a modifier
-- nobody has described yet must not stop a range from being recorded.
CREATE TABLE IF NOT EXISTS "definitions"."activity_modifier_definition" (
    "hash" BIGINT NOT NULL PRIMARY KEY,
    "name" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "icon_path" TEXT
);

INSERT INTO "definitions"."activity_modifier_definition" ("hash", "name", "description", "icon_path")
VALUES
    (40182179, 'Champion Foes', 'You will face [Disruption] Overload and [Stagger] Unstoppable Champions.', '/common/destiny2_content/icons/168464ee469b5ba09149e84cb39d334e.png'),
    (68890788, 'Air Superiority', 'Flying units do increased damage.', '/common/destiny2_content/icons/130884e49896d0d2a5a5827d4c53048b.png'),
    (197794292, 'Champion Foes', 'You will face [Shield-Piercing] Barrier and [Disruption] Overload Champions.', '/common/destiny2_content/icons/b7963b805843bcdaf21afaed5d11d387.png'),
    (426976067, 'Solar Surge', 'Bonus to outgoing Solar damage.', '/common/destiny2_content/icons/1f27bdc178bf645944119d6481f33656.png'),
    (1879148438, 'Prestige: Gladiator', 'Melee kills buff weapon damage, and weapon kills buff melee damage.', '/common/destiny2_content/icons/b64775aa58042a552290420157a84eae.png'),
    (1913890629, 'Prestige: Arsenal', 'Weapons have no reserve ammo. Emptying the clip of a weapon refills the clips of your holstered weapons.', '/common/destiny2_content/icons/68f06a8290bf6ad3fec1e25c893ac6e3.png'),
    (1990363418, 'Champion Foes', 'You will face [Shield-Piercing] Barrier and [Disruption] Overload Champions. Visit the Character or Mod Customization screen to view your active anti-Champion perks.', '/common/destiny2_content/icons/b7963b805843bcdaf21afaed5d11d387.png'),
    (2006149364, 'Champion Foes', 'You will face [Shield-Piercing] Barrier, [Disruption] Overload, and [Stagger] Unstoppable Champions. Visit the Character or Mod Customization screen to view your active anti-Champion perks.', '/common/destiny2_content/icons/70c843c68353be08b99389e2e910cb02.png'),
    (2691200658, 'Arc Surge', 'Bonus to outgoing Arc damage.', '/common/destiny2_content/icons/226a64add0dbb3919e3f34ae778fd9b8.png'),
    (2751349583, 'Match Game', 'Enemy shields are highly resistant to all unmatched elemental damage.', '/common/destiny2_content/icons/a57ade7e65268d49a17250fb45616184.png'),
    (3101164718, 'Chaff', 'Radar is disabled.', '/common/destiny2_content/icons/46fb1f205a75231701886092cb7b59ed.png'),
    (3196075844, 'Void Surge', 'Bonus to outgoing Void damage.', '/common/destiny2_content/icons/382ae8c952160e4272ffb0b852f55142.png'),
    (3307318061, 'Champion Foes', 'You will face [Disruption] Overload and [Stagger] Unstoppable Champions. Visit the Character or Mod Customization screen to view your active anti-Champion perks.', '/common/destiny2_content/icons/168464ee469b5ba09149e84cb39d334e.png'),
    (3809788899, 'Stasis Surge', 'Bonus to outgoing Stasis damage.', '/common/destiny2_content/icons/d542fb1a1171b0270cd83b5aa79f3e0d.png'),
    (3810297122, 'Strand Surge', 'Bonus to outgoing Strand damage.', '/common/destiny2_content/icons/e8ab8ba72b54125d2750e943ba6c824d.png'),
    (4038464106, 'Champion Foes', 'You will face [Shield-Piercing] Barrier, [Disruption] Overload, and [Stagger] Unstoppable Champions.', '/common/destiny2_content/icons/70c843c68353be08b99389e2e910cb02.png'),
    (4293009546, 'Prism', 'Attacks matching the periodically rotating focused element do more damage. Other elemental damage is reduced. Incoming damage is unaffected.', '/common/destiny2_content/icons/7cd52fc7131a02c6b03544df779cb8c6.png')
ON CONFLICT ("hash") DO NOTHING;

-- +goose Down
DROP TABLE IF EXISTS "definitions"."activity_modifier_definition";
