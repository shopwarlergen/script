-- LocalScript: EyeSpyhub - Auto Farm Level (Auto Quest by Level + Boss Priority + Stream Flight + Fixed Bring Mob)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

-- ==========================================
-- CẤU HÌNH MẶC ĐỊNH
-- ==========================================
local Config = {
	EnemyTag = "FarmableEnemy",
	FallbackFolderName = "Enemies",

	HeightOffset = 15,      -- Khoảng cách đứng phía trên quái (studs)
	MinHeight = 5,
	MaxHeight = 40,

	TweenSpeed = 150,       -- Tốc độ bay TweenService (studs/s)
	MinSpeed = 50,
	MaxSpeed = 350,

	BringRadius = 280,      -- Bán kính gom quái cùng tên quanh nhân vật (studs)
	AttackCooldown = 0.15,  -- Giãn cách giữa các nhịp đánh (giây)
	QuestRetryDelay = 2.0,  -- Thời gian chờ gọi lại nhận nhiệm vụ (giây)
	StreamRetryDelay = 1.5, -- Giãn cách gọi RequestStreamAroundAsync khi bay xa
	HitToken = "19275f94",  -- Tham số [4] của RE/RegisterHit
}

-- ==========================================
-- BẢNG DỮ LIỆU NHIỆM VỤ THEO LEVEL (SEA 1, SEA 2, SEA 3)
-- ==========================================
local QuestDatabase = {
	-- SEA 1 (Lv. 1 - 699)
	{ MinLv = 1,    MaxLv = 9,    QuestName = "BanditQuest1",        QuestIdx = 1, Enemy = "Bandit",                  IsBoss = false, FallbackPos = Vector3.new(1059.0, 16.5, 1549.0) },
	{ MinLv = 10,   MaxLv = 14,   QuestName = "JungleQuest",         QuestIdx = 1, Enemy = "Monkey",                  IsBoss = false, FallbackPos = Vector3.new(-1619.0, 21.0, 142.0) },
	{ MinLv = 15,   MaxLv = 19,   QuestName = "JungleQuest",         QuestIdx = 2, Enemy = "Gorilla",                 IsBoss = false, FallbackPos = Vector3.new(-1237.0, 6.5, -486.0) },
	{ MinLv = 20,   MaxLv = 29,   QuestName = "JungleQuest",         QuestIdx = 3, Enemy = "The Gorilla King",        IsBoss = true,  FallbackPos = Vector3.new(-1128.0, 40.5, -451.0) },
	{ MinLv = 30,   MaxLv = 39,   QuestName = "BuggyQuest1",         QuestIdx = 1, Enemy = "Pirate",                  IsBoss = false, FallbackPos = Vector3.new(-1140.0, 4.8, 3828.0) },
	{ MinLv = 40,   MaxLv = 54,   QuestName = "BuggyQuest1",         QuestIdx = 2, Enemy = "Brute",                   IsBoss = false, FallbackPos = Vector3.new(-1145.0, 15.0, 4350.0) },
	{ MinLv = 55,   MaxLv = 59,   QuestName = "BuggyQuest1",         QuestIdx = 3, Enemy = "Chef",                    IsBoss = true,  FallbackPos = Vector3.new(-1131.0, 14.0, 4080.0) },
	{ MinLv = 60,   MaxLv = 74,   QuestName = "DesertQuest",         QuestIdx = 1, Enemy = "Desert Bandit",           IsBoss = false, FallbackPos = Vector3.new(932.0, 6.5, 4484.0) },
	{ MinLv = 75,   MaxLv = 89,   QuestName = "DesertQuest",         QuestIdx = 2, Enemy = "Desert Officer",          IsBoss = false, FallbackPos = Vector3.new(1572.0, 10.5, 4373.0) },
	{ MinLv = 90,   MaxLv = 99,   QuestName = "SnowQuest",           QuestIdx = 1, Enemy = "Snow Bandit",             IsBoss = false, FallbackPos = Vector3.new(1289.0, 106.0, -1442.0) },
	{ MinLv = 100,  MaxLv = 104,  QuestName = "SnowQuest",           QuestIdx = 2, Enemy = "Snowman",                 IsBoss = false, FallbackPos = Vector3.new(1289.0, 106.0, -1442.0) },
	{ MinLv = 105,  MaxLv = 119,  QuestName = "SnowQuest",           QuestIdx = 3, Enemy = "Yeti",                    IsBoss = true,  FallbackPos = Vector3.new(1218.0, 138.0, -1488.0) },
	{ MinLv = 120,  MaxLv = 129,  QuestName = "MarineQuest2",        QuestIdx = 1, Enemy = "Chief Petty Officer",     IsBoss = false, FallbackPos = Vector3.new(-4855.0, 22.8, 4308.0) },
	{ MinLv = 130,  MaxLv = 149,  QuestName = "MarineQuest2",        QuestIdx = 2, Enemy = "Vice Admiral",            IsBoss = true,  FallbackPos = Vector3.new(-5078.0, 99.6, 4402.0) },
	{ MinLv = 150,  MaxLv = 174,  QuestName = "SkyQuest",            QuestIdx = 1, Enemy = "Sky Bandit",              IsBoss = false, FallbackPos = Vector3.new(-4981.0, 278.0, -2830.0) },
	{ MinLv = 175,  MaxLv = 189,  QuestName = "SkyQuest",            QuestIdx = 2, Enemy = "Dark Master",             IsBoss = false, FallbackPos = Vector3.new(-5250.0, 388.0, -2272.0) },
	{ MinLv = 190,  MaxLv = 209,  QuestName = "PrisonerQuest",       QuestIdx = 1, Enemy = "Prisoner",                IsBoss = false, FallbackPos = Vector3.new(5411.0, 96.0, 690.0) },
	{ MinLv = 210,  MaxLv = 219,  QuestName = "PrisonerQuest",       QuestIdx = 2, Enemy = "Dangerous Prisoner",      IsBoss = false, FallbackPos = Vector3.new(5411.0, 96.0, 690.0) },
	{ MinLv = 220,  MaxLv = 229,  QuestName = "ImpelQuest",          QuestIdx = 1, Enemy = "Warden",                  IsBoss = true,  FallbackPos = Vector3.new(5232.0, 5.0, 745.0) },
	{ MinLv = 230,  MaxLv = 239,  QuestName = "ImpelQuest",          QuestIdx = 2, Enemy = "Chief Warden",            IsBoss = true,  FallbackPos = Vector3.new(5232.0, 5.0, 745.0) },
	{ MinLv = 240,  MaxLv = 249,  QuestName = "ImpelQuest",          QuestIdx = 3, Enemy = "Swan",                    IsBoss = true,  FallbackPos = Vector3.new(5232.0, 5.0, 745.0) },
	{ MinLv = 250,  MaxLv = 274,  QuestName = "ColosseumQuest",      QuestIdx = 1, Enemy = "Toga Warrior",            IsBoss = false, FallbackPos = Vector3.new(-1770.0, 8.0, -2775.0) },
	{ MinLv = 275,  MaxLv = 299,  QuestName = "ColosseumQuest",      QuestIdx = 2, Enemy = "Gladiator",               IsBoss = false, FallbackPos = Vector3.new(-1274.0, 8.0, -3250.0) },
	{ MinLv = 300,  MaxLv = 324,  QuestName = "MagmaQuest",          QuestIdx = 1, Enemy = "Military Soldier",        IsBoss = false, FallbackPos = Vector3.new(-5363.0, 41.5, 8548.0) },
	{ MinLv = 325,  MaxLv = 349,  QuestName = "MagmaQuest",          QuestIdx = 2, Enemy = "Military Spy",            IsBoss = false, FallbackPos = Vector3.new(-5787.0, 75.0, 8651.0) },
	{ MinLv = 350,  MaxLv = 374,  QuestName = "MagmaQuest",          QuestIdx = 3, Enemy = "Magma Admiral",           IsBoss = true,  FallbackPos = Vector3.new(-5530.0, 228.0, 8859.0) },
	{ MinLv = 375,  MaxLv = 399,  QuestName = "FishmanQuest",        QuestIdx = 1, Enemy = "Fishman Warrior",         IsBoss = false, FallbackPos = Vector3.new(60859.0, 19.0, 1501.0) },
	{ MinLv = 400,  MaxLv = 424,  QuestName = "FishmanQuest",        QuestIdx = 2, Enemy = "Fishman Commando",        IsBoss = false, FallbackPos = Vector3.new(61891.0, 19.0, 1470.0) },
	{ MinLv = 425,  MaxLv = 449,  QuestName = "FishmanQuest",        QuestIdx = 3, Enemy = "Fishman Lord",            IsBoss = true,  FallbackPos = Vector3.new(61351.0, 31.0, 1113.0) },
	{ MinLv = 450,  MaxLv = 474,  QuestName = "SkyExp1Quest",        QuestIdx = 1, Enemy = "God's Guard",             IsBoss = false, FallbackPos = Vector3.new(-4698.0, 845.0, -1912.0) },
	{ MinLv = 475,  MaxLv = 499,  QuestName = "SkyExp1Quest",        QuestIdx = 2, Enemy = "Shanda",                  IsBoss = false, FallbackPos = Vector3.new(-7685.0, 5566.0, -502.0) },
	{ MinLv = 500,  MaxLv = 524,  QuestName = "SkyExp1Quest",        QuestIdx = 3, Enemy = "Wysper",                  IsBoss = true,  FallbackPos = Vector3.new(-7925.0, 5550.0, -636.0) },
	{ MinLv = 525,  MaxLv = 549,  QuestName = "SkyExp2Quest",        QuestIdx = 1, Enemy = "Royal Squad",             IsBoss = false, FallbackPos = Vector3.new(-7685.0, 5606.0, -1442.0) },
	{ MinLv = 550,  MaxLv = 574,  QuestName = "SkyExp2Quest",        QuestIdx = 2, Enemy = "Royal Soldier",           IsBoss = false, FallbackPos = Vector3.new(-7828.0, 5606.0, -1744.0) },
	{ MinLv = 575,  MaxLv = 624,  QuestName = "SkyExp2Quest",        QuestIdx = 3, Enemy = "Thunder God",             IsBoss = true,  FallbackPos = Vector3.new(-7748.0, 5658.0, -2273.0) },
	{ MinLv = 625,  MaxLv = 649,  QuestName = "FountainQuest",       QuestIdx = 1, Enemy = "Galley Pirate",           IsBoss = false, FallbackPos = Vector3.new(5589.0, 45.0, 3996.0) },
	{ MinLv = 650,  MaxLv = 674,  QuestName = "FountainQuest",       QuestIdx = 2, Enemy = "Galley Captain",          IsBoss = false, FallbackPos = Vector3.new(5649.0, 39.0, 4936.0) },
	{ MinLv = 675,  MaxLv = 699,  QuestName = "FountainQuest",       QuestIdx = 3, Enemy = "Cyborg",                  IsBoss = true,  FallbackPos = Vector3.new(6130.0, 10.0, 3915.0) },

	-- SEA 2 (Lv. 700 - 1499 — Tọa độ khớp 100% dữ liệu workspace._WorldOrigin của bạn)
	{ MinLv = 700,  MaxLv = 724,  QuestName = "Area1Quest",          QuestIdx = 1, Enemy = "Raider",                  IsBoss = false, FallbackPos = Vector3.new(-607.4, 40.0, 2202.4) },
	{ MinLv = 725,  MaxLv = 749,  QuestName = "Area1Quest",          QuestIdx = 2, Enemy = "Mercenary",               IsBoss = false, FallbackPos = Vector3.new(-924.7, 72.9, 1788.1) },
	{ MinLv = 750,  MaxLv = 774,  QuestName = "Area1Quest",          QuestIdx = 3, Enemy = "Diamond",                 IsBoss = true,  FallbackPos = Vector3.new(-1711.4, 211.0, -97.1) },
	{ MinLv = 775,  MaxLv = 799,  QuestName = "Area2Quest",          QuestIdx = 1, Enemy = "Swan Pirate",             IsBoss = false, FallbackPos = Vector3.new(967.2, 73.0, 1180.8) },
	{ MinLv = 800,  MaxLv = 849,  QuestName = "Area2Quest",          QuestIdx = 2, Enemy = "Factory Staff",           IsBoss = false, FallbackPos = Vector3.new(936.1, 72.8, -71.2) },
	{ MinLv = 850,  MaxLv = 874,  QuestName = "Area2Quest",          QuestIdx = 3, Enemy = "Jeremy",                  IsBoss = true,  FallbackPos = Vector3.new(2338.0, 451.4, 700.1) },
	{ MinLv = 875,  MaxLv = 899,  QuestName = "MarineQuest3",        QuestIdx = 1, Enemy = "Marine Lieutenant",       IsBoss = false, FallbackPos = Vector3.new(-2766.1, 71.0, -3144.7) },
	{ MinLv = 900,  MaxLv = 924,  QuestName = "MarineQuest3",        QuestIdx = 2, Enemy = "Marine Captain",          IsBoss = false, FallbackPos = Vector3.new(-1805.4, 73.0, -3313.3) },
	{ MinLv = 925,  MaxLv = 949,  QuestName = "MarineQuest3",        QuestIdx = 3, Enemy = "Orbitus",                 IsBoss = true,  FallbackPos = Vector3.new(-2138.5, 75.9, -4326.5) },
	{ MinLv = 950,  MaxLv = 974,  QuestName = "ZombieQuest",         QuestIdx = 1, Enemy = "Zombie",                  IsBoss = false, FallbackPos = Vector3.new(-5766.6, 47.5, -824.7) },
	{ MinLv = 975,  MaxLv = 999,  QuestName = "ZombieQuest",         QuestIdx = 2, Enemy = "Vampire",                 IsBoss = false, FallbackPos = Vector3.new(-6277.3, 9.0, -1269.4) },
	{ MinLv = 1000, MaxLv = 1049, QuestName = "SnowMountainQuest",   QuestIdx = 1, Enemy = "Snow Trooper",            IsBoss = false, FallbackPos = Vector3.new(392.2, 400.8, -5207.7) },
	{ MinLv = 1050, MaxLv = 1099, QuestName = "SnowMountainQuest",   QuestIdx = 2, Enemy = "Winter Warrior",          IsBoss = false, FallbackPos = Vector3.new(1205.5, 428.8, -5397.4) },
	{ MinLv = 1100, MaxLv = 1124, QuestName = "IceSideQuest",        QuestIdx = 1, Enemy = "Lab Subordinate",         IsBoss = false, FallbackPos = Vector3.new(-5693.3, 81.7, -4628.3) },
	{ MinLv = 1125, MaxLv = 1149, QuestName = "IceSideQuest",        QuestIdx = 2, Enemy = "Horned Warrior",          IsBoss = false, FallbackPos = Vector3.new(-6182.0, 29.2, -5914.2) },
	{ MinLv = 1150, MaxLv = 1174, QuestName = "IceSideQuest",        QuestIdx = 3, Enemy = "Smoke Admiral",           IsBoss = true,  FallbackPos = Vector3.new(-4857.4, 233.7, -5583.2) },
	{ MinLv = 1175, MaxLv = 1199, QuestName = "FireSideQuest",       QuestIdx = 1, Enemy = "Magma Ninja",             IsBoss = false, FallbackPos = Vector3.new(-5846.0, 50.3, -5671.0) },
	{ MinLv = 1200, MaxLv = 1249, QuestName = "FireSideQuest",       QuestIdx = 2, Enemy = "Lava Pirate",             IsBoss = false, FallbackPos = Vector3.new(-5218.4, 29.8, -4999.9) },
	{ MinLv = 1250, MaxLv = 1274, QuestName = "ShipQuest1",          QuestIdx = 1, Enemy = "Ship Deckhand",           IsBoss = false, FallbackPos = Vector3.new(1176.3, 125.6, 33119.1) },
	{ MinLv = 1275, MaxLv = 1299, QuestName = "ShipQuest1",          QuestIdx = 2, Enemy = "Ship Engineer",           IsBoss = false, FallbackPos = Vector3.new(1025.7, 43.7, 32740.9) },
	{ MinLv = 1300, MaxLv = 1324, QuestName = "ShipQuest2",          QuestIdx = 1, Enemy = "Ship Steward",            IsBoss = false, FallbackPos = Vector3.new(815.0, 125.8, 33376.2) },
	{ MinLv = 1325, MaxLv = 1349, QuestName = "ShipQuest2",          QuestIdx = 2, Enemy = "Ship Officer",            IsBoss = false, FallbackPos = Vector3.new(694.5, 179.9, 33112.6) },
	{ MinLv = 1350, MaxLv = 1374, QuestName = "FrostQuest",          QuestIdx = 1, Enemy = "Arctic Warrior",          IsBoss = false, FallbackPos = Vector3.new(6271.3, 27.6, -6151.5) },
	{ MinLv = 1375, MaxLv = 1399, QuestName = "FrostQuest",          QuestIdx = 2, Enemy = "Snow Lurker",             IsBoss = false, FallbackPos = Vector3.new(5484.4, 27.6, -6733.8) },
	{ MinLv = 1400, MaxLv = 1424, QuestName = "FrostQuest",          QuestIdx = 3, Enemy = "Awakened Ice Admiral",    IsBoss = true,  FallbackPos = Vector3.new(6551.8, 325.3, -6989.9) },
	{ MinLv = 1425, MaxLv = 1449, QuestName = "ForgottenQuest",      QuestIdx = 1, Enemy = "Sea Soldier",             IsBoss = false, FallbackPos = Vector3.new(-2840.1, 27.5, -9814.4) },
	{ MinLv = 1450, MaxLv = 1474, QuestName = "ForgottenQuest",      QuestIdx = 2, Enemy = "Water Fighter",           IsBoss = false, FallbackPos = Vector3.new(-3512.0, 239.1, -10346.9) },
	{ MinLv = 1475, MaxLv = 1499, QuestName = "ForgottenQuest",      QuestIdx = 3, Enemy = "Tide Keeper",             IsBoss = true,  FallbackPos = Vector3.new(-3760.4, 83.3, -11585.7) },

	-- SEA 3 (Lv. 1500 - 2800)
	{ MinLv = 1500, MaxLv = 1524, QuestName = "PiratePortQuest",     QuestIdx = 1, Enemy = "Pirate Millionaire",      IsBoss = false, FallbackPos = Vector3.new(-712.0, 98.0, 5711.0) },
	{ MinLv = 1525, MaxLv = 1549, QuestName = "PiratePortQuest",     QuestIdx = 2, Enemy = "Pistol Billionaire",      IsBoss = false, FallbackPos = Vector3.new(-723.0, 147.0, 5931.0) },
	{ MinLv = 1550, MaxLv = 1574, QuestName = "PiratePortQuest",     QuestIdx = 3, Enemy = "Stone",                   IsBoss = true,  FallbackPos = Vector3.new(-1049.0, 40.0, 6791.0) },
	{ MinLv = 1575, MaxLv = 1599, QuestName = "DragonCrewQuest",     QuestIdx = 1, Enemy = "Dragon Crew Warrior",     IsBoss = false, FallbackPos = Vector3.new(7021.0, 55.0, -730.0) },
	{ MinLv = 1600, MaxLv = 1624, QuestName = "DragonCrewQuest",     QuestIdx = 2, Enemy = "Dragon Crew Archer",      IsBoss = false, FallbackPos = Vector3.new(6625.0, 378.0, 244.0) },
	{ MinLv = 1625, MaxLv = 1649, QuestName = "VenomCrewQuest",      QuestIdx = 1, Enemy = "Hydra Enforcer",          IsBoss = false, FallbackPos = Vector3.new(4547.0, 1001.0, 334.0) },
	{ MinLv = 1650, MaxLv = 1674, QuestName = "VenomCrewQuest",      QuestIdx = 2, Enemy = "Venomous Assailant",      IsBoss = false, FallbackPos = Vector3.new(4674.0, 1134.0, 847.0) },
	{ MinLv = 1675, MaxLv = 1699, QuestName = "VenomCrewQuest",      QuestIdx = 3, Enemy = "Hydra Leader",            IsBoss = true,  FallbackPos = Vector3.new(5821.0, 1019.0, -73.0) },
	{ MinLv = 1700, MaxLv = 1724, QuestName = "MarineTreeIsland",    QuestIdx = 1, Enemy = "Marine Commodore",        IsBoss = false, FallbackPos = Vector3.new(2401.0, 123.0, -7589.0) },
	{ MinLv = 1725, MaxLv = 1749, QuestName = "MarineTreeIsland",    QuestIdx = 2, Enemy = "Marine Rear Admiral",     IsBoss = false, FallbackPos = Vector3.new(3588.0, 229.0, -7085.0) },
	{ MinLv = 1750, MaxLv = 1774, QuestName = "MarineTreeIsland",    QuestIdx = 3, Enemy = "Kilo Admiral",            IsBoss = true,  FallbackPos = Vector3.new(2904.0, 509.0, -7349.0) },
	{ MinLv = 1775, MaxLv = 1799, QuestName = "DeepForestIsland3",   QuestIdx = 1, Enemy = "Fishman Raider",          IsBoss = false, FallbackPos = Vector3.new(-10941.0, 332.0, -8760.0) },
	{ MinLv = 1800, MaxLv = 1824, QuestName = "DeepForestIsland3",   QuestIdx = 2, Enemy = "Fishman Captain",         IsBoss = false, FallbackPos = Vector3.new(-11035.0, 332.0, -9087.0) },
	{ MinLv = 1825, MaxLv = 1849, QuestName = "DeepForestIsland",    QuestIdx = 1, Enemy = "Forest Pirate",           IsBoss = false, FallbackPos = Vector3.new(-13446.0, 413.0, -7760.0) },
	{ MinLv = 1850, MaxLv = 1874, QuestName = "DeepForestIsland",    QuestIdx = 2, Enemy = "Mythological Pirate",     IsBoss = false, FallbackPos = Vector3.new(-13510.0, 584.0, -6987.0) },
	{ MinLv = 1875, MaxLv = 1899, QuestName = "DeepForestIsland",    QuestIdx = 3, Enemy = "Captain Elephant",        IsBoss = true,  FallbackPos = Vector3.new(-13393.0, 319.0, -8423.0) },
	{ MinLv = 1900, MaxLv = 1924, QuestName = "DeepForestIsland2",   QuestIdx = 1, Enemy = "Jungle Pirate",           IsBoss = false, FallbackPos = Vector3.new(-11778.0, 426.0, -10592.0) },
	{ MinLv = 1925, MaxLv = 1949, QuestName = "DeepForestIsland2",   QuestIdx = 2, Enemy = "Musketeer Pirate",        IsBoss = false, FallbackPos = Vector3.new(-13282.0, 496.0, -9565.0) },
	{ MinLv = 1950, MaxLv = 1974, QuestName = "DeepForestIsland2",   QuestIdx = 3, Enemy = "Beautiful Pirate",        IsBoss = true,  FallbackPos = Vector3.new(5312.0, 20.0, -10.0) },
	{ MinLv = 1975, MaxLv = 1999, QuestName = "HauntedQuest1",       QuestIdx = 1, Enemy = "Reborn Skeleton",         IsBoss = false, FallbackPos = Vector3.new(-8764.0, 142.0, 5963.0) },
	{ MinLv = 2000, MaxLv = 2024, QuestName = "HauntedQuest1",       QuestIdx = 2, Enemy = "Living Zombie",           IsBoss = false, FallbackPos = Vector3.new(-10103.0, 138.0, 5955.0) },
	{ MinLv = 2025, MaxLv = 2049, QuestName = "HauntedQuest2",       QuestIdx = 1, Enemy = "Demonic Soul",            IsBoss = false, FallbackPos = Vector3.new(-9579.0, 6.0, 6194.0) },
	{ MinLv = 2050, MaxLv = 2074, QuestName = "HauntedQuest2",       QuestIdx = 2, Enemy = "Posessed Mummy",          IsBoss = false, FallbackPos = Vector3.new(-9579.0, 6.0, 6194.0) },
	{ MinLv = 2075, MaxLv = 2099, QuestName = "NutIslandQuest",      QuestIdx = 1, Enemy = "Peanut Scout",            IsBoss = false, FallbackPos = Vector3.new(-1993.0, 187.0, -10103.0) },
	{ MinLv = 2100, MaxLv = 2124, QuestName = "NutIslandQuest",      QuestIdx = 2, Enemy = "Peanut President",        IsBoss = false, FallbackPos = Vector3.new(-2215.0, 159.0, -10474.0) },
	{ MinLv = 2125, MaxLv = 2149, QuestName = "IceCreamIslandQuest", QuestIdx = 1, Enemy = "Ice Cream Chef",          IsBoss = false, FallbackPos = Vector3.new(-877.0, 118.0, -11032.0) },
	{ MinLv = 2150, MaxLv = 2174, QuestName = "IceCreamIslandQuest", QuestIdx = 2, Enemy = "Ice Cream Commander",     IsBoss = false, FallbackPos = Vector3.new(-877.0, 118.0, -11032.0) },
	{ MinLv = 2175, MaxLv = 2199, QuestName = "IceCreamIslandQuest", QuestIdx = 3, Enemy = "Cake Queen",              IsBoss = true,  FallbackPos = Vector3.new(-715.0, 381.0, -11010.0) },
	{ MinLv = 2200, MaxLv = 2224, QuestName = "CakeQuest1",          QuestIdx = 1, Enemy = "Cookie Crafter",          IsBoss = false, FallbackPos = Vector3.new(-2021.0, 38.0, -12028.0) },
	{ MinLv = 2225, MaxLv = 2249, QuestName = "CakeQuest1",          QuestIdx = 2, Enemy = "Cake Guard",              IsBoss = false, FallbackPos = Vector3.new(-1418.0, 38.0, -12255.0) },
	{ MinLv = 2250, MaxLv = 2274, QuestName = "CakeQuest2",          QuestIdx = 1, Enemy = "Baking Staff",            IsBoss = false, FallbackPos = Vector3.new(-1932.0, 38.0, -12848.0) },
	{ MinLv = 2275, MaxLv = 2299, QuestName = "CakeQuest2",          QuestIdx = 2, Enemy = "Head Baker",              IsBoss = false, FallbackPos = Vector3.new(-2123.0, 110.0, -12897.0) },
	{ MinLv = 2300, MaxLv = 2324, QuestName = "ChocQuest1",          QuestIdx = 1, Enemy = "Cocoa Warrior",           IsBoss = false, FallbackPos = Vector3.new(110.0, 81.0, -12245.0) },
	{ MinLv = 2325, MaxLv = 2349, QuestName = "ChocQuest1",          QuestIdx = 2, Enemy = "Chocolate Bar Battler",   IsBoss = false, FallbackPos = Vector3.new(579.0, 81.0, -12298.0) },
	{ MinLv = 2350, MaxLv = 2374, QuestName = "ChocQuest2",          QuestIdx = 1, Enemy = "Sweet Thief",             IsBoss = false, FallbackPos = Vector3.new(450.0, 81.0, -12581.0) },
	{ MinLv = 2375, MaxLv = 2399, QuestName = "ChocQuest2",          QuestIdx = 2, Enemy = "Candy Rebel",             IsBoss = false, FallbackPos = Vector3.new(47.0, 81.0, -12889.0) },
	{ MinLv = 2400, MaxLv = 2424, QuestName = "CandyQuest1",         QuestIdx = 1, Enemy = "Candy Pirate",            IsBoss = false, FallbackPos = Vector3.new(-1437.0, 17.0, -14385.0) },
	{ MinLv = 2425, MaxLv = 2449, QuestName = "CandyQuest1",         QuestIdx = 2, Enemy = "Snow Demon",              IsBoss = false, FallbackPos = Vector3.new(-916.0, 17.0, -14638.0) },
	{ MinLv = 2450, MaxLv = 2474, QuestName = "TikiQuest1",          QuestIdx = 1, Enemy = "Isle Outlaw",             IsBoss = false, FallbackPos = Vector3.new(-16162.0, 11.0, -96.0) },
	{ MinLv = 2475, MaxLv = 2499, QuestName = "TikiQuest1",          QuestIdx = 2, Enemy = "Island Boy",              IsBoss = false, FallbackPos = Vector3.new(-16357.0, 20.0, 1005.0) },
	{ MinLv = 2500, MaxLv = 2524, QuestName = "TikiQuest2",          QuestIdx = 1, Enemy = "Sun-kissed Warrior",      IsBoss = false, FallbackPos = Vector3.new(-16357.0, 20.0, 1005.0) },
	{ MinLv = 2525, MaxLv = 2549, QuestName = "TikiQuest2",          QuestIdx = 2, Enemy = "Isle Champion",           IsBoss = false, FallbackPos = Vector3.new(-16848.0, 21.0, 1041.0) },
	{ MinLv = 2550, MaxLv = 2574, QuestName = "TikiQuest3",          QuestIdx = 1, Enemy = "Serpent Hunter",          IsBoss = false, FallbackPos = Vector3.new(-16621.0, 121.0, 1290.0) },
	{ MinLv = 2575, MaxLv = 2800, QuestName = "TikiQuest3",          QuestIdx = 2, Enemy = "Skull Slayer",            IsBoss = false, FallbackPos = Vector3.new(-16811.0, 84.0, 1542.0) },
}

-- ==========================================
-- TRẠNG THÁI HỆ THỐNG
-- ==========================================
local isFarming = false
local autoEquipEnabled = true
local bringMobEnabled = true
local autoQuestEnabled = true

local selectedWeaponType = "Melee" -- "Melee" hoặc "Sword"
local activeQuestEntry = nil
local currentTarget = nil
local lockedBringCFrame = nil
local activeTween = nil
local lastTweenGoal = nil
local lastAttackTime = 0
local lastQuestAttempt = 0
local lastStreamTime = 0
local isRequestingQuest = false

local farmConnection = nil
local bringSteppedConn = nil
local noclipConnection = nil
local charToolRemovedConn = nil
local originalCollideStates = {}

-- ==========================================
-- TIỆN ÍCH NHÂN VẬT & LEVEL
-- ==========================================
local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function getPlayerLevel()
	local data = LocalPlayer:FindFirstChild("Data")
	local lvObj = data and data:FindFirstChild("Level")
	if lvObj and lvObj:IsA("ValueBase") then
		return tonumber(lvObj.Value) or 1
	end
	local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
	local lsLv = leaderstats and leaderstats:FindFirstChild("Level")
	if lsLv and lsLv:IsA("ValueBase") then
		return tonumber(lsLv.Value) or 1
	end
	return 1
end

local function normalizeEnemyName(rawName)
	if not rawName then return "" end
	local cleaned = tostring(rawName)
	cleaned = string.gsub(cleaned, "%s*%[Lv%.%s*%d+%]", "")
	cleaned = string.gsub(cleaned, "%s*%[Raid Boss%]", "")
	cleaned = string.gsub(cleaned, "%s*%[Boss%]", "")
	cleaned = string.gsub(cleaned, "%s*Respawn Marker", "")
	cleaned = string.match(cleaned, "^%s*(.-)%s*$") or cleaned
	return string.lower(cleaned)
end

local function isSameEnemyType(modelOrSpawnName, targetEnemyName)
	return normalizeEnemyName(modelOrSpawnName) == normalizeEnemyName(targetEnemyName)
end

-- ==========================================
-- AUTO EQUIP (MELEE / SWORD — HỖ TRỢ TÊN ANH & VIỆT)
-- ==========================================
local MeleeKeywords = {
	"võ", "quyền", "cước", "cận chiến", "melee", "combat", "karate", "step",
	"electro", "electric", "dragon", "superhuman", "godhuman", "sanguine",
	"claw", "talon", "sharkman", "water kung", "dark step", "death step"
}

local SwordKeywords = {
	"kiếm", "đao", "song kiếm", "sword", "katana", "cutlass", "blade",
	"saber", "bisento", "yoru", "rengoku", "gravity", "cdk", "ttk", "pole",
	"trident", "scythe", "cane", "dagger", "anchor", "shisui", "wando", "saddi"
}

local ExcludeKeywords = {
	"trái", "fruit", "súng", "gun", "kabucha", "slingshot", "musket",
	"flintlock", "cannon", "bizarre", "acidum", "bazooka", "soul guitar"
}

local function containsAnyKeyword(str, keywordList)
	if not str or str == "" then return false end
	local lower = string.lower(str)
	for _, kw in ipairs(keywordList) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isExcludedWeapon(tool)
	local combined = table.concat({
		tostring(tool.Name or ""),
		tostring(tool.ToolTip or ""),
		tostring(tool:GetAttribute("WeaponType") or ""),
		tostring(tool:GetAttribute("Type") or "")
	}, " ")
	return containsAnyKeyword(combined, ExcludeKeywords)
end

local function matchesWeaponType(tool, weaponType)
	if not tool or not tool:IsA("Tool") then return false end
	if isExcludedWeapon(tool) then return false end

	local combined = table.concat({
		tostring(tool.Name or ""),
		tostring(tool.ToolTip or ""),
		tostring(tool:GetAttribute("WeaponType") or ""),
		tostring(tool:GetAttribute("Type") or "")
	}, " ")

	if weaponType == "Melee" then
		if containsAnyKeyword(combined, SwordKeywords) then return false end
		return containsAnyKeyword(combined, MeleeKeywords)
	elseif weaponType == "Sword" then
		return containsAnyKeyword(combined, SwordKeywords)
	end
	return false
end

local function findBestWeaponTool(weaponType)
	local char = LocalPlayer.Character
	local backpack = LocalPlayer:FindFirstChild("Backpack")

	if char then
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped and matchesWeaponType(equipped, weaponType) then
			return equipped
		end
	end

	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if matchesWeaponType(item, weaponType) then
				return item
			end
		end
		if weaponType == "Melee" then
			for _, item in ipairs(backpack:GetChildren()) do
				if item:IsA("Tool") and not isExcludedWeapon(item) and not containsAnyKeyword(item.Name, SwordKeywords) then
					return item
				end
			end
		end
	end
	return nil
end

local function equipSelectedWeapon()
	if not autoEquipEnabled then return end
	local char, _, hum = getCharacterParts()
	if not char or not hum or hum.Health <= 0 then return end

	local currentTool = char:FindFirstChildOfClass("Tool")
	if currentTool and matchesWeaponType(currentTool, selectedWeaponType) then
		return
	end

	local targetTool = findBestWeaponTool(selectedWeaponType)
	if targetTool and targetTool.Parent ~= char then
		pcall(function()
			hum:EquipTool(targetTool)
		end)
	end
end

local function bindCharacterAutoEquip(char)
	if charToolRemovedConn then
		charToolRemovedConn:Disconnect()
		charToolRemovedConn = nil
	end
	if not char then return end
	charToolRemovedConn = char.ChildRemoved:Connect(function(child)
		if autoEquipEnabled and child:IsA("Tool") then
			task.defer(function()
				if autoEquipEnabled then
					equipSelectedWeapon()
				end
			end)
		end
	end)
end

if LocalPlayer.Character then
	bindCharacterAutoEquip(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(bindCharacterAutoEquip)

-- ==========================================
-- QUÉT QUÁI (ƯU TIÊN COLLECTIONSERVICE -> WORKSPACE.ENEMIES)
-- ==========================================
local function isEnemyAlive(model)
	if not model or not model:IsA("Model") or not model:IsDescendantOf(workspace) then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	return hum ~= nil and hum.Health > 0 and hrp ~= nil
end

-- Thứ tự ưu tiên: 1. Tag "FarmableEnemy" -> 2. workspace.Enemies
local function getEnemyPool()
	local tagged = CollectionService:GetTagged(Config.EnemyTag)
	local validTagged = {}
	for _, inst in ipairs(tagged) do
		if inst:IsA("Model") and inst:IsDescendantOf(workspace) then
			table.insert(validTagged, inst)
		end
	end
	if #validTagged > 0 then
		return validTagged
	end

	local folder = workspace:FindFirstChild(Config.FallbackFolderName)
	local folderModels = {}
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") then
				table.insert(folderModels, child)
			end
		end
	end
	return folderModels
end

local function getNearestLivingEnemy(targetEnemyName)
	local _, myHRP = getCharacterParts()
	if not myHRP or not targetEnemyName then return nil end

	local pool = getEnemyPool()
	local nearestModel = nil
	local shortestDist = math.huge

	for _, model in ipairs(pool) do
		if isSameEnemyType(model.Name, targetEnemyName) and isEnemyAlive(model) then
			local targetHRP = model:FindFirstChild("HumanoidRootPart")
			local dist = (targetHRP.Position - myHRP.Position).Magnitude
			if dist < shortestDist then
				shortestDist = dist
				nearestModel = model
			end
		end
	end
	return nearestModel
end

local function isBossSpawned(bossName)
	for _, model in ipairs(getEnemyPool()) do
		if isSameEnemyType(model.Name, bossName) and isEnemyAlive(model) then
			return true
		end
	end
	-- Kiểm tra thêm trong ReplicatedStorage (một số bản lưu Boss đang sống trong ReplicatedStorage khi chưa stream)
	for _, child in ipairs(ReplicatedStorage:GetChildren()) do
		if child:IsA("Model") and isSameEnemyType(child.Name, bossName) then
			local hum = child:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				return true
			end
		end
	end
	return false
end

-- ==========================================
-- TỰ ĐỘNG CHỌN NHIỆM VỤ & TỌA ĐỘ SPAWN THEO LEVEL
-- ==========================================
local worldSpawnCache = nil
local function buildWorldSpawnCache()
	if worldSpawnCache then return worldSpawnCache end
	worldSpawnCache = {}

	local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
	if worldOrigin then
		for _, desc in ipairs(worldOrigin:GetDescendants()) do
			if desc:IsA("BasePart") or desc:IsA("Model") then
				local norm = normalizeEnemyName(desc.Name)
				if norm ~= "" and not worldSpawnCache[norm] then
					local pos = desc:IsA("BasePart") and desc.Position or desc:GetPivot().Position
					worldSpawnCache[norm] = pos
				end
			end
		end
	end
	return worldSpawnCache
end

local function isEnemyAvailableInCurrentSea(enemyName)
	local cache = buildWorldSpawnCache()
	local norm = normalizeEnemyName(enemyName)
	if cache[norm] then
		return true
	end
	for _, model in ipairs(getEnemyPool()) do
		if isSameEnemyType(model.Name, enemyName) then
			return true
		end
	end
	return false
end

local function getQuestSpawnPosition(questEntry)
	if not questEntry then return nil end
	local cache = buildWorldSpawnCache()
	local norm = normalizeEnemyName(questEntry.Enemy)
	return cache[norm] or questEntry.FallbackPos
end

local function selectBestQuestForLevel(playerLv)
	local bestRegular = nil
	local bestBoss = nil

	for _, entry in ipairs(QuestDatabase) do
		if playerLv >= entry.MinLv and isEnemyAvailableInCurrentSea(entry.Enemy) then
			if entry.IsBoss then
				-- Chỉ ưu tiên Boss khi Boss thực sự đang xuất hiện trong server
				if isBossSpawned(entry.Enemy) then
					if not bestBoss or entry.MinLv > bestBoss.MinLv then
						bestBoss = entry
					end
				end
			else
				if not bestRegular or entry.MinLv > bestRegular.MinLv then
					bestRegular = entry
				end
			end
		end
	end

	-- Nếu có Boss phù hợp cấp độ đang xuất hiện -> ưu tiên đánh Boss trước, hạ xong tự quay về bestRegular
	return bestBoss or bestRegular
end

-- ==========================================
-- GOM QUÁI (FIXED BRING MOB — LỰC HỮU HẠN + FULL NO-COLLIDE)
-- ==========================================
local function maintainSimulationRadius()
	pcall(function()
		if type(sethiddenproperty) == "function" then
			sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge)
			sethiddenproperty(LocalPlayer, "MaxSimulationRadius", math.huge)
		end
		if type(setsimulationradius) == "function" then
			setsimulationradius(math.huge, math.huge)
		end
	end)
end

local function cleanupBringMob()
	lockedBringCFrame = nil
	for _, model in ipairs(getEnemyPool()) do
		local hrp = model:FindFirstChild("HumanoidRootPart")
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hrp then
			local bp = hrp:FindFirstChild("EyeSpyBringBP")
			if bp then bp:Destroy() end
		end
		if hum then
			hum.AutoRotate = true
			if hum.WalkSpeed == 0 then
				hum.WalkSpeed = 16
			end
		end
	end
end

local function bringSameNameEnemies(anchorTarget)
	if not bringMobEnabled or not anchorTarget or not isEnemyAlive(anchorTarget) then
		return
	end

	local _, myHRP = getCharacterParts()
	local anchorHRP = anchorTarget:FindFirstChild("HumanoidRootPart")
	if not myHRP or not anchorHRP then return end

	maintainSimulationRadius()

	if not lockedBringCFrame then
		lockedBringCFrame = anchorHRP.CFrame
	end

	local targetPos = lockedBringCFrame.Position
	local pool = getEnemyPool()

	for _, model in ipairs(pool) do
		if isSameEnemyType(model.Name, anchorTarget.Name) and isEnemyAlive(model) then
			local hrp = model:FindFirstChild("HumanoidRootPart")
			local hum = model:FindFirstChildOfClass("Humanoid")
			if hrp and (hrp.Position - myHRP.Position).Magnitude <= Config.BringRadius then
				pcall(function()
					for _, part in ipairs(model:GetDescendants()) do
						if part:IsA("BasePart") then
							part.CanCollide = false
							part.Massless = true
						end
					end

					if hum then
						hum.WalkSpeed = 0
						hum.JumpPower = 0
						hum.AutoRotate = false
					end

					local bp = hrp:FindFirstChild("EyeSpyBringBP")
					if not bp then
						bp = Instance.new("BodyPosition")
						bp.Name = "EyeSpyBringBP"
						bp.MaxForce = Vector3.new(1e7, 1e7, 1e7) -- Lực hữu hạn chuẩn tránh lỗi NaN
						bp.P = 50000
						bp.D = 1000
						bp.Parent = hrp
					end
					bp.Position = targetPos

					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					hrp.CFrame = lockedBringCFrame
				end)
			end
		end
	end
end

-- ==========================================
-- DI CHUYỂN TWEEN, STREAM BẢN ĐỒ & NOCLIP NỘI BỘ
-- ==========================================
local function cancelActiveTween()
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	lastTweenGoal = nil
end

local function enableInternalNoclip()
	if noclipConnection then return end
	noclipConnection = RunService.Stepped:Connect(function()
		local char = LocalPlayer.Character
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				if originalCollideStates[part] == nil then
					originalCollideStates[part] = part.CanCollide
				end
				part.CanCollide = false
			end
		end
	end)
end

local function disableInternalNoclip()
	if noclipConnection then
		noclipConnection:Disconnect()
		noclipConnection = nil
	end
	for part, prevCollide in pairs(originalCollideStates) do
		if part and part.Parent then
			part.CanCollide = prevCollide
		end
	end
	table.clear(originalCollideStates)
end

local function requestStreamAround(pos)
	local now = os.clock()
	if now - lastStreamTime < Config.StreamRetryDelay then
		return
	end
	lastStreamTime = now
	pcall(function()
		LocalPlayer:RequestStreamAroundAsync(pos)
	end)
end

local function moveSmoothlyTo(myHRP, targetPos, lookAtPos)
	local lookCFrame = CFrame.lookAt(targetPos, lookAtPos)
	local distance = (myHRP.Position - targetPos).Magnitude

	myHRP.AssemblyLinearVelocity = Vector3.zero
	myHRP.AssemblyAngularVelocity = Vector3.zero

	if distance > 3.5 then
		if not activeTween or not lastTweenGoal or (lastTweenGoal - targetPos).Magnitude > 4.0 then
			cancelActiveTween()
			lastTweenGoal = targetPos
			local duration = math.max(distance / Config.TweenSpeed, 0.05)
			local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear)
			activeTween = TweenService:Create(myHRP, tweenInfo, { CFrame = lookCFrame })
			activeTween:Play()
		end
		return false
	else
		cancelActiveTween()
		myHRP.CFrame = lookCFrame
		return true
	end
end

-- ==========================================
-- AUTO QUEST (COMMF_ STARTQUEST THEO LEVEL)
-- ==========================================
local function isGuiTrulyVisible(guiObj)
	if not guiObj or not guiObj:IsA("GuiObject") then return false end
	if not guiObj.Visible or guiObj.AbsoluteSize.X < 10 or guiObj.AbsoluteSize.Y < 8 then
		return false
	end

	local parent = guiObj.Parent
	while parent do
		if parent:IsA("GuiObject") then
			if not parent.Visible then return false end
		elseif parent:IsA("LayerCollector") then
			if not parent.Enabled then return false end
			break
		end
		parent = parent.Parent
	end
	return true
end

local function hasActiveQuest()
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then return false end

	for _, gui in ipairs(playerGui:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Name ~= "EyeSpyhub_AutoFarmLevel" and gui.Enabled then
			for _, desc in ipairs(gui:GetDescendants()) do
				if desc:IsA("TextLabel") and isGuiTrulyVisible(desc) then
					if desc.AbsolutePosition.X < 400 then
						local txt = string.lower(desc.Text or "")
						if string.find(txt, "đánh bại", 1, true)
							or string.find(txt, "tiêu diệt", 1, true)
							or string.find(txt, "defeat", 1, true) then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

local function tryTakeQuestByLevel(questEntry)
	if not autoQuestEnabled or not questEntry or isRequestingQuest then return end
	if hasActiveQuest() then return end

	local now = os.clock()
	if now - lastQuestAttempt < Config.QuestRetryDelay then
		return
	end

	isRequestingQuest = true
	lastQuestAttempt = now

	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")

		if commF and commF:IsA("RemoteFunction") then
			pcall(function()
				commF:InvokeServer("StartQuest", questEntry.QuestName, questEntry.QuestIdx)
			end)
		end

		task.wait(0.35)
		lastQuestAttempt = os.clock()
		isRequestingQuest = false
	end)
end

-- ==========================================
-- HỆ THỐNG TẤN CÔNG (COMBAT)
-- ==========================================
local function getCombatRemotes()
	local modules = ReplicatedStorage:FindFirstChild("Modules")
	local net = modules and modules:FindFirstChild("Net")
	if not net then return nil, nil end
	return net:FindFirstChild("RE/RegisterAttack"), net:FindFirstChild("RE/RegisterHit")
end

local function attackTarget(target)
	if not target or not isEnemyAlive(target) then return end

	local now = os.clock()
	if now - lastAttackTime < Config.AttackCooldown then
		return
	end
	lastAttackTime = now

	local char = LocalPlayer.Character
	local equippedTool = char and char:FindFirstChildOfClass("Tool")
	if equippedTool then
		pcall(function()
			equippedTool:Activate()
		end)
	end

	local hitPart = target:FindFirstChild("LeftUpperArm") or target:FindFirstChild("HumanoidRootPart")
	if not hitPart then return end

	local extraHits = {}
	local anchorHRP = target:FindFirstChild("HumanoidRootPart")
	if anchorHRP then
		for _, model in ipairs(getEnemyPool()) do
			if model ~= target and isSameEnemyType(model.Name, target.Name) and isEnemyAlive(model) then
				local otherHRP = model:FindFirstChild("HumanoidRootPart")
				local otherPart = model:FindFirstChild("LeftUpperArm") or otherHRP
				if otherHRP and otherPart and (otherHRP.Position - anchorHRP.Position).Magnitude <= Config.BringRadius then
					table.insert(extraHits, { model, otherPart })
				end
			end
		end
	end

	local registerAttack, registerHit = getCombatRemotes()
	if registerAttack and registerHit then
		local attackArgs = {
			[1] = 0.4000000059604645,
			[2] = 4,
		}
		registerAttack:FireServer(unpack(attackArgs))

		local hitArgs = {
			[1] = hitPart,
			[2] = extraHits,
			[4] = Config.HitToken,
		}
		registerHit:FireServer(unpack(hitArgs))
	end
end

-- ==========================================
-- GIAO DIỆN ĐƠN GIẢN (EYESPYHUB - AUTO FARM LEVEL)
-- ==========================================
local parentGui = (type(gethui) == "function" and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
local oldGui = parentGui:FindFirstChild("EyeSpyhub_AutoFarmLevel")
if oldGui then oldGui:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "EyeSpyhub_AutoFarmLevel"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = parentGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 280, 0, 314)
MainFrame.Position = UDim2.new(0.5, -140, 0.22, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 29)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 8)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(55, 60, 72)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 30)
TopBar.BackgroundColor3 = Color3.fromRGB(30, 33, 40)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 8)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -40, 1, 0)
TitleLabel.Position = UDim2.new(0, 10, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "EyeSpyhub - Auto Farm Level"
TitleLabel.TextColor3 = Color3.fromRGB(235, 240, 248)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 13
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -30, 0, 1)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(220, 85, 85)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 13
CloseBtn.Parent = TopBar

do
	local dragging, dragStart, startPos
	TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainFrame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -20, 0, 26)
StatusLabel.Position = UDim2.new(0, 10, 0, 36)
StatusLabel.BackgroundColor3 = Color3.fromRGB(30, 33, 40)
StatusLabel.Text = string.format("Lv.%d | Sẵn sàng", getPlayerLevel())
StatusLabel.TextColor3 = Color3.fromRGB(165, 200, 245)
StatusLabel.Font = Enum.Font.GothamSemibold
StatusLabel.TextSize = 11
StatusLabel.Parent = MainFrame

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 5)
StatusCorner.Parent = StatusLabel

local function setStatus(msg)
	StatusLabel.Text = msg
end

-- Nút Auto Quest theo Level
local AutoQuestBtn = Instance.new("TextButton")
AutoQuestBtn.Size = UDim2.new(1, -20, 0, 28)
AutoQuestBtn.Position = UDim2.new(0, 10, 0, 68)
AutoQuestBtn.BackgroundColor3 = Color3.fromRGB(46, 135, 95)
AutoQuestBtn.Text = "Auto Quest (Theo Level): ON"
AutoQuestBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AutoQuestBtn.Font = Enum.Font.GothamSemibold
AutoQuestBtn.TextSize = 12
AutoQuestBtn.Parent = MainFrame

local AqCorner = Instance.new("UICorner")
AqCorner.CornerRadius = UDim.new(0, 5)
AqCorner.Parent = AutoQuestBtn

AutoQuestBtn.MouseButton1Click:Connect(function()
	autoQuestEnabled = not autoQuestEnabled
	lastQuestAttempt = 0
	AutoQuestBtn.Text = autoQuestEnabled and "Auto Quest (Theo Level): ON" or "Auto Quest (Theo Level): OFF"
	AutoQuestBtn.BackgroundColor3 = autoQuestEnabled and Color3.fromRGB(46, 135, 95) or Color3.fromRGB(45, 50, 62)
end)

-- Hàng Auto Equip + Chọn Melee / Sword
local AutoEquipBtn = Instance.new("TextButton")
AutoEquipBtn.Size = UDim2.new(0.56, -12, 0, 28)
AutoEquipBtn.Position = UDim2.new(0, 10, 0, 102)
AutoEquipBtn.BackgroundColor3 = Color3.fromRGB(46, 135, 95)
AutoEquipBtn.Text = "Auto Equip: ON"
AutoEquipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AutoEquipBtn.Font = Enum.Font.GothamSemibold
AutoEquipBtn.TextSize = 12
AutoEquipBtn.Parent = MainFrame

local AeCorner = Instance.new("UICorner")
AeCorner.CornerRadius = UDim.new(0, 5)
AeCorner.Parent = AutoEquipBtn

local WeaponTypeBtn = Instance.new("TextButton")
WeaponTypeBtn.Size = UDim2.new(0.44, -12, 0, 28)
WeaponTypeBtn.Position = UDim2.new(0.56, 2, 0, 102)
WeaponTypeBtn.BackgroundColor3 = Color3.fromRGB(58, 95, 160)
WeaponTypeBtn.Text = "Type: Melee"
WeaponTypeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
WeaponTypeBtn.Font = Enum.Font.GothamSemibold
WeaponTypeBtn.TextSize = 12
WeaponTypeBtn.Parent = MainFrame

local WtCorner = Instance.new("UICorner")
WtCorner.CornerRadius = UDim.new(0, 5)
WtCorner.Parent = WeaponTypeBtn

AutoEquipBtn.MouseButton1Click:Connect(function()
	autoEquipEnabled = not autoEquipEnabled
	AutoEquipBtn.Text = autoEquipEnabled and "Auto Equip: ON" or "Auto Equip: OFF"
	AutoEquipBtn.BackgroundColor3 = autoEquipEnabled and Color3.fromRGB(46, 135, 95) or Color3.fromRGB(45, 50, 62)
	if autoEquipEnabled then
		equipSelectedWeapon()
	end
end)

WeaponTypeBtn.MouseButton1Click:Connect(function()
	selectedWeaponType = (selectedWeaponType == "Melee") and "Sword" or "Melee"
	WeaponTypeBtn.Text = "Type: " .. selectedWeaponType
	if autoEquipEnabled then
		local char, _, hum = getCharacterParts()
		if char and hum then
			hum:UnequipTools()
		end
		equipSelectedWeapon()
	end
end)

-- Nút Bring Mob (Gom quái)
local BringMobBtn = Instance.new("TextButton")
BringMobBtn.Size = UDim2.new(1, -20, 0, 28)
BringMobBtn.Position = UDim2.new(0, 10, 0, 136)
BringMobBtn.BackgroundColor3 = Color3.fromRGB(46, 135, 95)
BringMobBtn.Text = "Bring Mob (Gom Quái): ON"
BringMobBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
BringMobBtn.Font = Enum.Font.GothamSemibold
BringMobBtn.TextSize = 12
BringMobBtn.Parent = MainFrame

local BmCorner = Instance.new("UICorner")
BmCorner.CornerRadius = UDim.new(0, 5)
BmCorner.Parent = BringMobBtn

BringMobBtn.MouseButton1Click:Connect(function()
	bringMobEnabled = not bringMobEnabled
	BringMobBtn.Text = bringMobEnabled and "Bring Mob (Gom Quái): ON" or "Bring Mob (Gom Quái): OFF"
	BringMobBtn.BackgroundColor3 = bringMobEnabled and Color3.fromRGB(46, 135, 95) or Color3.fromRGB(45, 50, 62)
	if not bringMobEnabled then
		cleanupBringMob()
	end
end)

-- Thanh trượt độ cao & tốc độ bay
local function createSlider(yPos, labelPrefix, unitText, minVal, maxVal, defaultVal, onChanged)
	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -20, 0, 42)
	container.Position = UDim2.new(0, 10, 0, yPos)
	container.BackgroundTransparency = 1
	container.Parent = MainFrame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 16)
	title.BackgroundTransparency = 1
	title.Text = string.format("%s: %d %s", labelPrefix, defaultVal, unitText)
	title.TextColor3 = Color3.fromRGB(215, 222, 235)
	title.Font = Enum.Font.Gotham
	title.TextSize = 11
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = container

	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, 0, 0, 12)
	track.Position = UDim2.new(0, 0, 0, 20)
	track.BackgroundColor3 = Color3.fromRGB(40, 44, 54)
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = container

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local alpha0 = (defaultVal - minVal) / (maxVal - minVal)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(alpha0, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(70, 150, 245)
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local sliding = false
	local function updateFromInput(inputPos)
		local relX = math.clamp((inputPos.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local value = math.floor(minVal + (maxVal - minVal) * relX + 0.5)
		fill.Size = UDim2.new(relX, 0, 1, 0)
		title.Text = string.format("%s: %d %s", labelPrefix, value, unitText)
		onChanged(value)
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromInput(input.Position)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromInput(input.Position)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)
end

createSlider(170, "Height Offset", "studs", Config.MinHeight, Config.MaxHeight, Config.HeightOffset, function(val)
	Config.HeightOffset = val
end)

createSlider(216, "Tween Speed", "studs/s", Config.MinSpeed, Config.MaxSpeed, Config.TweenSpeed, function(val)
	Config.TweenSpeed = val
end)

-- Nút chính bật/tắt Auto Farm Level
local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(1, -20, 0, 36)
ToggleBtn.Position = UDim2.new(0, 10, 0, 266)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(185, 58, 58)
ToggleBtn.Text = "Auto Farm Level: OFF"
ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 13
ToggleBtn.Parent = MainFrame

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.CornerRadius = UDim.new(0, 6)
ToggleCorner.Parent = ToggleBtn

-- ==========================================
-- VÒNG LẶP ĐIỀU KHIỂN AUTO FARM LEVEL
-- ==========================================
local function stopAutoFarm()
	isFarming = false
	isRequestingQuest = false
	ToggleBtn.Text = "Auto Farm Level: OFF"
	ToggleBtn.BackgroundColor3 = Color3.fromRGB(185, 58, 58)

	if farmConnection then
		farmConnection:Disconnect()
		farmConnection = nil
	end
	if bringSteppedConn then
		bringSteppedConn:Disconnect()
		bringSteppedConn = nil
	end

	cleanupBringMob()
	cancelActiveTween()
	disableInternalNoclip()
	currentTarget = nil
	activeQuestEntry = nil
	setStatus(string.format("Lv.%d | Đã dừng", getPlayerLevel()))
end

local function startAutoFarm()
	isFarming = true
	ToggleBtn.Text = "Auto Farm Level: ON"
	ToggleBtn.BackgroundColor3 = Color3.fromRGB(46, 160, 88)
	enableInternalNoclip()

	if farmConnection then farmConnection:Disconnect() end
	if bringSteppedConn then bringSteppedConn:Disconnect() end

	bringSteppedConn = RunService.Stepped:Connect(function()
		if isFarming and bringMobEnabled and currentTarget then
			bringSameNameEnemies(currentTarget)
		end
	end)

	farmConnection = RunService.Heartbeat:Connect(function()
		if not isFarming then return end

		local _, myHRP, myHum = getCharacterParts()
		if not myHRP or not myHum or myHum.Health <= 0 then
			cancelActiveTween()
			setStatus("Waiting for character...")
			return
		end

		equipSelectedWeapon()

		-- Bước 1: Xác định nhiệm vụ & bãi quái phù hợp nhất với Level hiện tại
		local currentLv = getPlayerLevel()
		local bestQuest = selectBestQuestForLevel(currentLv)
		if not bestQuest then
			cancelActiveTween()
			setStatus(string.format("Lv.%d | Không tìm thấy bãi phù hợp", currentLv))
			return
		end

		-- Nếu nhiệm vụ tối ưu thay đổi (lên cấp bãi mới hoặc Boss vừa hồi sinh)
		if not activeQuestEntry or activeQuestEntry.Enemy ~= bestQuest.Enemy then
			activeQuestEntry = bestQuest
			currentTarget = nil
			lockedBringCFrame = nil
			cancelActiveTween()
		end

		-- Bước 2: Tự động nhận nhiệm vụ phù hợp Level nếu chưa có nhiệm vụ
		if autoQuestEnabled and not hasActiveQuest() then
			tryTakeQuestByLevel(activeQuestEntry)
		end

		-- Bước 3: Tìm quái còn sống gần nhất thuộc nhiệm vụ hiện tại
		if not currentTarget or not isSameEnemyType(currentTarget.Name, activeQuestEntry.Enemy) or not isEnemyAlive(currentTarget) then
			cancelActiveTween()
			currentTarget = getNearestLivingEnemy(activeQuestEntry.Enemy)
			if currentTarget then
				local th = currentTarget:FindFirstChild("HumanoidRootPart")
				lockedBringCFrame = th and th.CFrame or nil
			else
				lockedBringCFrame = nil
			end
		end

		-- Bước 4: Nếu chưa thấy Model quái -> bay tới tọa độ spawn trong _WorldOrigin & stream bản đồ
		if not currentTarget then
			local spawnPos = getQuestSpawnPosition(activeQuestEntry)
			if spawnPos then
				local hoverSpawnPos = spawnPos + Vector3.new(0, Config.HeightOffset, 0)
				local distToSpawn = (myHRP.Position - hoverSpawnPos).Magnitude
				requestStreamAround(spawnPos)

				if distToSpawn > 15 then
					setStatus(string.format("Lv.%d | Bay tới: %s (%dm)", currentLv, activeQuestEntry.Enemy, math.floor(distToSpawn)))
					moveSmoothlyTo(myHRP, hoverSpawnPos, spawnPos)
				else
					cancelActiveTween()
					setStatus("Waiting for enemy to spawn")
				end
			else
				setStatus("Waiting for enemy to spawn")
			end
			return
		end

		local bossTag = activeQuestEntry.IsBoss and " [BOSS]" or ""
		setStatus(string.format("Lv.%d | Farm: %s%s", currentLv, activeQuestEntry.Enemy, bossTag))

		local targetHRP = currentTarget:FindFirstChild("HumanoidRootPart")
		if not targetHRP then return end

		-- Bước 5: Gom quái & giữ vị trí phía trên mục tiêu
		bringSameNameEnemies(currentTarget)

		local basePos = (bringMobEnabled and lockedBringCFrame and lockedBringCFrame.Position) or targetHRP.Position
		local desiredPos = basePos + Vector3.new(0, Config.HeightOffset, 0)
		moveSmoothlyTo(myHRP, desiredPos, basePos)

		-- Bước 6: Tấn công
		attackTarget(currentTarget)
	end)
end

ToggleBtn.MouseButton1Click:Connect(function()
	if isFarming then
		stopAutoFarm()
	else
		startAutoFarm()
	end
end)

CloseBtn.MouseButton1Click:Connect(function()
	if charToolRemovedConn then
		charToolRemovedConn:Disconnect()
		charToolRemovedConn = nil
	end
	stopAutoFarm()
	ScreenGui:Destroy()
end)
