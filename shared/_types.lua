---@meta

---@alias SubstanceId "weed" | "alcohol"
---@alias SettingsSection "general" | "substances" | "products" | "medicines" | "shops" | "dealers" | "chat"

---@class CallbackResponse
---@field success boolean
---@field error? string Shown to the player as is
---@field data? table

---@class UiConfig
---@field currency string
---@field locale string
---@field debug boolean
---@field locales table<string, string> Admin panel texts (admin_ keys) in the active language

---@class KeyConfig
---@field control integer
---@field label string

---@class GeneralSettings
---@field hudCommandSeconds number
---@field keys { puff: KeyConfig, drop: KeyConfig }
---@field session { allowInVehicle: boolean, cancelOnRagdoll: boolean, droppedPropSeconds: number }
---@field interaction { target: boolean, distance: number, maxDistance: number }
---@field tickSeconds number
---@field saveMinutes number

---@class SubstanceConfig
---@field label string Locale key
---@field puffsToAddict integer
---@field startLevel number
---@field decayPerMinute number
---@field withdrawalBelow number
---@field withdrawalTiers number[] Three descending values
---@field satietyAt number
---@field excessDecayPerMinute number
---@field overdoseAbove number
---@field blackoutAt number
---@field excessAfterBlackout number
---@field blackoutSeconds number

---@class TreatmentState
---@field doses integer Legal doses taken so far
---@field elapsed number Minutes online since the last dose

---@class AddictionRecord
---@field puffs integer Puffs taken before becoming addicted
---@field addicted boolean
---@field level number 0-100, the HUD bar
---@field excess number 0-100, hidden overdose build-up (never saved)
---@field treatment TreatmentState?

---@class LegalMedicineConfig
---@field doses integer
---@field minGapMinutes number
---@field maxGapMinutes number
---@field intensity number[] Withdrawal strength after 1, 2, ... doses

---@class ProductProp
---@field model string
---@field bone integer
---@field pos { x: number, y: number, z: number }
---@field rot { x: number, y: number, z: number }

---@class ProductVisual
---@field anim { dict: string, clip: string, flag: integer }
---@field props ProductProp[]

---@class ProductConfig
---@field substance SubstanceId
---@field kind "single" | "tool" | "edible" | "grinder"
---@field label string Locale key
---@field puffs integer? Puffs / sips per session (single, tool)
---@field puffMs integer How long one puff takes
---@field useMs integer? How long the one-off animation takes (edible, grinder)
---@field consumes string? Item used up per session (tool) or per use (grinder)
---@field produces { item: string, count: integer }? (grinder)
---@field delaySeconds integer? (edible)
---@field gain { puffs: integer, level: number, excess: number }
---@field bzzz ProductVisual?
---@field fallback ProductVisual

---@class ShopConfig
---@field enabled boolean
---@field label string Locale key
---@field account "cash" | "bank"
---@field blip { sprite: integer, color: integer, scale: number }?
---@field ped string?
---@field locations { x: number, y: number, z: number, w: number }[]
---@field items { item: string, price: integer }[]

---@class MedicineConfig
---@field substance SubstanceId
---@field kind "legal" | "illegal"
---@field label string Locale key
---@field legal LegalMedicineConfig?
---@field sideEffectChance number?

---@class ClientAddiction
---@field id SubstanceId
---@field label string
---@field addicted boolean
---@field level number
---@field tier integer 0-3 withdrawal tier
---@field overdosed boolean
---@field intensity number Withdrawal strength multiplier from an ongoing treatment

---@class DealerProduct
---@field item string
---@field basePrice integer Asking price per unit
---@field minFactor number[] Hidden lowest price range, as a share of basePrice
---@field insultFactor number Unit offers below basePrice * this are insults
---@field aliases string[] Words that name this product in a typed message

---@class DealerConfig
---@field name string
---@field ped string
---@field weapon string
---@field hours { from: integer, to: integer }? In-game hours; nil = always answers
---@field patience integer
---@field crew { count: integer, ped: string, weapon: string }? Guards at the meeting
---@field area string? Where the dealer hangs out (shown in the contacts)
---@field number string? Phone number: the keypad calls him with it
---@field purity { min: number, max: number }? Quality range of the drugs, %
---@field startRating number? 1-5, counts as 3 votes
---@field meetPoints { x: number, y: number, z: number, w: number }[]
---@field products DealerProduct[]

---@class DealersSettings
---@field phone { item: string, brand: string }
---@field replyDelay number[] Seconds, min and max
---@field blockMinutes number
---@field hostileMinutes number
---@field meetMinutes number
---@field maxAmount integer
---@field payment { type: "account" | "item", name: string }
---@field dispatch boolean
---@field list table<string, DealerConfig>

---@class ChatSettings
---@field enabled boolean
---@field vpnMessageRiskPercent number
---@field usernameMin integer
---@field usernameMax integer
---@field maxRoomsPerUser integer
---@field maxListings integer
---@field listingHours number
---@field historyLimit integer
---@field referral { enabled: boolean, price: integer, account: string, ped: string, codeHours: number, locations: { x: number, y: number, z: number, w: number }[] }
---@field fixedRooms { id: string, name: string }[]

---@class Haggle
---@field item string
---@field ask integer Current asking price per unit
---@field min integer Hidden lowest price per unit
---@field insult number
---@field patience integer
---@field agreed integer? Agreed total
---@field counterTotal integer? Last counter offer total
