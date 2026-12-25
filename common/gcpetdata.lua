-- common/gcpetdata.lua: BST Ready moves by kind, from a maintained public BST GearSwap file's lists
-- (tp_based_ready_moves, magic_ready_moves, debuff_ready_moves, multi_hit_ready_moves, physical_debuff_ready_moves).
-- Read by gcinclude.WearPetAction (Ready_<Kind> sets) and /meeb import (gcgsimport: its rules).
return {
    TP = {
            'Sic', 'Somersault', 'Dust Cloud', 'Foot Kick', 'Sheep Song', 'Sheep Charge', 'Lamb Chop', 'Rage', 'Head Butt',
            'Scream', 'Dream Flower', 'Wild Oats', 'Leaf Dagger', 'Claw Cyclone', 'Razor Fang', 'Roar', 'Gloeosuccus',
            'Palsy Pollen', 'Soporific', 'Cursed Sphere', 'Geist Wall', 'Numbing Noise', 'Frogkick', 'Nimble Snap',
            'Cyclotail', 'Spoil', 'Rhino Guard', 'Rhino Attack', 'Hi-Freq Field', 'Sandpit', 'Sandblast',
            'Mandibular Bite', 'Metallic Body', 'Bubble Shower', 'Bubble Curtain', 'Scissor Guard', 'Grapple',
            'Spinning Top', 'Double Claw', 'Filamented Hold', 'Spore', 'Blockhead', 'Secretion', 'Fireball', 'Tail Blow',
            'Plaguebreath', 'Brain Crush', 'Infrasonics', 'Needleshot', 'Chaotic Eye', 'Blaster', 'Ripper Fang',
            'Intimidate', 'Recoil Dive', 'Water Wall', 'Snow Cloud', 'Wild Carrot', 'Sudden Lunge', 'Noisome Powder',
            'Wing Slap', 'Beak Lunge', 'Suction', 'Drainkiss', 'Acid Mist', 'Back Heel', 'Jettatura', 'Choke Breath',
            'Fantod', 'Charged Whisker', 'Purulent Ooze', 'Corrosive Ooze', 'Tortoise Stomp', 'Harden Shell',
            'Aqua Breath', 'Sensilla Blades', 'Tegmina Buffet', 'Sweeping Gouge', 'Zealous Snort', 'Tickling Tendrils',
            'Pecking Flurry', 'Pestilent Plume', 'Foul Waters', 'Spider Web', 'Crossthrash', 'Venom Shower',
            'Mega Scissors', 'Fluid Toss', 'Fluid Spread', 'Digest', 'Rhinowrecker', 'Disembowel', 'Extirpating Salvo',
            'Frenzied Rage'
    },
    Magic = {
            'Dust Cloud', 'Sheep Song', 'Scream', 'Dream Flower', 'Roar', 'Gloeosuccus', 'Palsy Pollen', 'Soporific',
            'Cursed Sphere', 'Venom', 'Geist Wall', 'Toxic Spit', 'Numbing Noise', 'Spoil', 'Hi-Freq Field', 'Sandpit',
            'Sandblast', 'Venom Spray', 'Bubble Shower', 'Filamented Hold', 'Silence Gas', 'Spore', 'Dark Spore',
            'Fireball', 'Plaguebreath', 'Infrasonics', 'Chaotic Eye', 'Blaster', 'Intimidate', 'Snow Cloud',
            'Noisome Powder', 'TP Drainkiss', 'Jettatura', 'Charged Whisker', 'Purulent Ooze', 'Corrosive Ooze',
            'Aqua Breath', 'Molting Plumage', 'Stink Bomb', 'Nectarous Deluge', 'Nepenthic Plunge', 'Pestilent Plume',
            'Foul Waters', 'Spider Web', 'Nihility Song', 'Venom Shower', 'Digest',
            'Acid Mist', 'Acid Spray', 'Drainkiss', 'Predatory Glare'
    },
    Debuff = {
            'Dust Cloud', 'Sheep Song', 'Scream', 'Dream Flower', 'Roar', 'Gloeosuccus', 'Palsy Pollen', 'Soporific',
            'Geist Wall', 'Numbing Noise', 'Spoil', 'Hi-Freq Field', 'Sandpit', 'Sandblast', 'Filamented Hold', 'Spore',
            'Fireball', 'Infrasonics', 'Chaotic Eye', 'Blaster', 'Intimidate', 'Noisome Powder', 'TP Drainkiss',
            'Jettatura', 'Purulent Ooze', 'Corrosive Ooze', 'Pestilent Plume', 'Spider Web', 'Nihility Song',
            'Predatory Glare'
    },
    MultiHit = {
            'Pentapeck', 'Tickling Tendrils', 'Sweeping Gouge', 'Chomp Rush', 'Wing Slap', 'Pecking Flurry'
    },
    PhysicalDebuff = {
            'Sudden Lunge', 'Extirpating Salvo', 'Choke Breath'
    },
}
