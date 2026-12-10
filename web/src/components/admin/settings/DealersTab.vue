<template>
    <div class="flex flex-col gap-3">
        <SettingsCard title="Phone & items" :icon="Smartphone" description="The burner phone item, its battery and the power bank.">
            <div class="grid grid-cols-3 gap-3">
                <TextField v-model="draft.phone.item" label="Phone item" :hint="t('admin_help_phone_item')" />
                <TextField v-model="draft.phone.brand" label="Brand on the phone" :hint="t('admin_help_phone_brand')" />
                <NumberField v-model="draft.phone.drainPerMinute" label="Battery use (% per minute open)" :hint="t('admin_help_drain')" :min="0" :max="100" :step="0.5" />
                <TextField v-model="draft.phone.batteryItem" label="Battery item" :hint="t('admin_help_battery_item')" />
                <TextField v-model="draft.phone.powerbankItem" label="Power bank item" :hint="t('admin_help_powerbank_item')" />
            </div>
        </SettingsCard>

        <SettingsCard title="SIM cards" :icon="CardSim" description="SIM items, how fast they wear out and how much each one raises the tip-off chance." :default-open="false">
            <div class="grid grid-cols-3 gap-3">
                <TextField v-model="draft.phone.simItem" label="SIM card item (fresh)" :hint="t('admin_help_sim_item')" />
                <TextField v-model="draft.phone.simUsedItem" label="Used SIM card item" :hint="t('admin_help_sim_used_item')" />
                <TextField v-model="draft.phone.simBurnedItem" label="Burned SIM card item" :hint="t('admin_help_sim_burned_item')" />
                <NumberField v-model="draft.phone.simFreshMultiplier" label="Fresh SIM tip-off ×" :hint="t('admin_help_sim_fresh_mult')" :min="0" :max="20" :step="0.1" />
                <NumberField v-model="draft.phone.simUsedMultiplier" label="Used SIM tip-off ×" :hint="t('admin_help_sim_used_mult')" :min="0" :max="20" :step="0.1" />
                <NumberField v-model="draft.phone.simBurnedMultiplier" label="Burned SIM tip-off ×" :hint="t('admin_help_sim_burned_mult')" :min="0" :max="20" :step="0.1" />
                <NumberField v-model="draft.phone.simUsedAfter" label="SIM used after (uses)" :hint="t('admin_help_sim_used_after')" :min="1" />
                <NumberField v-model="draft.phone.simBurnedAfter" label="SIM burned after (uses)" :hint="t('admin_help_sim_burned_after')" :min="1" />
            </div>
        </SettingsCard>

        <SettingsCard title="VPN & police" :icon="Siren" description="What the VPN costs and how often dealing without one tips off the police." :default-open="false">
            <div class="grid grid-cols-3 gap-3">
                <NumberField v-model="draft.phone.vpnPrice" label="VPN price" :hint="t('admin_help_vpn_price')" :min="0" />
                <TextField v-model="draft.phone.vpnAccount" label="VPN paid from account" :hint="t('admin_help_vpn_account')" />
                <NumberField v-model="draft.phone.vpnHours" label="VPN lasts (hours)" :hint="t('admin_help_vpn_hours')" :min="1" :max="720" />
                <NumberField v-model="draft.vpnRiskPercent" label="Tip-off per deal without VPN (%)" :hint="t('admin_help_vpn_deal')" :min="0" :max="100" />
                <NumberField v-model="draft.vpnMessageRiskPercent" label="Tip-off per message without VPN (%)" :hint="t('admin_help_vpn_message')" :min="0" :max="100" />
            </div>
            <SettingRow label="Police alert" :description="t('admin_help_dispatch')">
                <Switch v-model="draft.dispatch" />
            </SettingRow>
        </SettingsCard>

        <SettingsCard title="Haggling & meetings" :icon="Handshake" description="How dealers reply, how long they hold a grudge and how deals are paid." :default-open="false">
            <div class="grid grid-cols-4 gap-3">
                <NumberField v-model="draft.replyDelay[0]" label="Reply delay min (s)" :hint="t('admin_help_delay_min')" :min="0" :max="60" />
                <NumberField v-model="draft.replyDelay[1]" label="Reply delay max (s)" :hint="t('admin_help_delay_max')" :min="0" :max="60" />
                <NumberField v-model="draft.blockMinutes" label="Blocked after patience (min)" :hint="t('admin_help_block_minutes')" :min="1" :max="1440" />
                <NumberField v-model="draft.hostileMinutes" label="Won't sell after a gunfight (min)" :hint="t('admin_help_hostile_minutes')" :min="1" :max="1440" />
                <NumberField v-model="draft.meetMinutes" label="Time to reach the meet (min)" :hint="t('admin_help_meet_minutes')" :min="1" :max="1440" />
                <NumberField v-model="draft.maxAmount" label="Most units per order" :hint="t('admin_help_max_amount')" :min="1" :max="100" />
                <SelectMenu v-model="draft.payment.type" :options="paymentTypes" label="Paid with" :hint="t('admin_help_payment_type')" size="sm" />
                <TextField v-model="draft.payment.name" :label="draft.payment.type === 'item' ? 'Money item' : 'Account (cash, bank, black_money…)'" :hint="t('admin_help_payment_name')" />
            </div>
        </SettingsCard>

        <SettingsCard
            v-if="draft.unlocks"
            title="Contacts & unlocks"
            :icon="BookUser"
            description="Phones only know saved numbers. Who is saved in a new phone, and how players learn the other dealers' numbers."
            :default-open="false"
        >
            <SettingsGroup title="New phones">
                <TextField
                    :model-value="(draft.unlocks.startContacts ?? []).join(', ')" label="Saved in every new phone (dealer ids, comma separated)" :hint="t('admin_help_start_contacts')"
                    @update:model-value="draft.unlocks.startContacts = String($event ?? '').split(',').map((id) => id.trim()).filter(Boolean)"
                />
            </SettingsGroup>

            <SettingsGroup title="Rex (HSChat referral NPC)" :hint="t('admin_help_rex_unlocks')">
                <div v-for="(step, index) in draft.unlocks.rex" :key="`rex${index}`" class="flex items-end gap-2">
                    <div class="grid flex-1 grid-cols-2 gap-2">
                        <TextField v-model="step.dealer" label="Dealer id" />
                        <NumberField v-model="step.deals" label="After this many deals" :min="0" :max="100000" />
                    </div>
                    <DeleteButton @click="draft.unlocks.rex.splice(index, 1)" />
                </div>
                <Button size="sm" variant="outline" class="self-start" @click="draft.unlocks.rex.push({ dealer: '', deals: 10 })">
                    <Plus class="size-3.5" /> Add introduction
                </Button>
            </SettingsGroup>

            <SettingsGroup title="Doc's number" :hint="t('admin_help_doc_unlocks')">
                <div class="grid grid-cols-3 gap-3">
                    <TextField v-model="draft.unlocks.doc.dealer" label="Dealer id" />
                    <NumberField v-model="draft.unlocks.doc.withdrawalTier" label="Dealer tells it at withdrawal tier (0 = off)" :min="0" :max="3" />
                    <div />
                    <TextField v-model="draft.unlocks.doc.pharmacyShop" label="Pharmacy shop id" />
                    <NumberField v-model="draft.unlocks.doc.pharmacySpend" label="Pharmacist whispers after spending ($, 0 = off)" :min="0" />
                    <div />
                    <TextField v-model="draft.unlocks.doc.fromDealer" label="Dealer who passes it on (empty = off)" />
                    <NumberField v-model="draft.unlocks.doc.fromDealerDeals" label="After this many deals with him" :min="0" />
                </div>
            </SettingsGroup>
        </SettingsCard>

        <div class="flex gap-4">
            <ItemList v-model="selected" :items="ids" :tag="(id) => draft.list[id]?.name ?? ''" @add="add" />

            <div class="min-w-0 flex-1">
                <EmptyState v-if="!dealer" title="Pick a dealer" description="Or add a new one on the left." :icon="UserRound" />

                <section v-else class="card">
                    <div class="flex items-center gap-2">
                        <h3 class="card-title">{{ selected }}</h3>
                        <DeleteButton label="Delete" class="ml-auto" @click="remove" />
                    </div>

                    <SettingsGroup title="Contact">
                        <div class="grid grid-cols-3 gap-3">
                            <TextField v-model="dealer.name" label="Name in the phone" :hint="t('admin_help_dealer_name')" />
                            <TextField v-model="dealer.number" label="Phone number" :hint="t('admin_help_dealer_number')" />
                            <TextField v-model="dealer.area" label="Area" :hint="t('admin_help_dealer_area')" />
                            <NumberField v-model="dealer.patience" label="Patience" :hint="t('admin_help_patience')" :min="1" :max="10" />
                            <NumberField v-model="dealer.startRating" label="Start rating (1-5)" :hint="t('admin_help_dealer_rating')" :min="1" :max="5" :step="0.5" />
                        </div>
                        <SettingRow label="Answers at any hour" :description="t('admin_help_any_hour')">
                            <Switch :model-value="!dealer.hours" @update:model-value="toggleHours" />
                        </SettingRow>
                        <div v-if="dealer.hours" class="grid grid-cols-3 gap-3">
                            <NumberField v-model="dealer.hours.from" label="From (hour)" :hint="t('admin_help_hour_from')" :min="0" :max="23" />
                            <NumberField v-model="dealer.hours.to" label="To (hour)" :hint="t('admin_help_hour_to')" :min="0" :max="23" />
                        </div>
                    </SettingsGroup>

                    <SettingsGroup title="Dealer & guards">
                        <div class="grid grid-cols-3 gap-3">
                            <TextField v-model="dealer.ped" label="Ped model" :hint="t('admin_help_dealer_ped')" />
                            <TextField v-model="dealer.weapon" label="Weapon" :hint="t('admin_help_dealer_weapon')" />
                            <NumberField v-model="dealer.crew.count" label="Guards (0 = alone)" :hint="t('admin_help_crew_count')" :min="0" :max="4" />
                            <TextField v-model="dealer.crew.ped" label="Guard ped model" :hint="t('admin_help_crew_ped')" />
                            <TextField v-model="dealer.crew.weapon" label="Guard weapon" :hint="t('admin_help_crew_weapon')" />
                        </div>
                    </SettingsGroup>

                    <SettingsGroup title="Products" :hint="t('admin_help_dealer_products')">
                        <div class="grid grid-cols-3 gap-3">
                            <NumberField v-model="dealer.purity.min" label="Quality from (%)" :hint="t('admin_help_purity_min')" :min="0" :max="100" />
                            <NumberField v-model="dealer.purity.max" label="Quality to (%, 0 = none)" :hint="t('admin_help_purity_max')" :min="0" :max="100" />
                        </div>
                        <div v-for="(product, index) in dealer.products" :key="`p${index}`" class="flex items-end gap-2">
                            <div class="grid flex-1 grid-cols-6 gap-2">
                                <TextField v-model="product.item" label="Item" />
                                <NumberField v-model="product.basePrice" label="Price" :min="1" />
                                <NumberField v-model="product.minFactor[0]" label="Lowest from" :min="0.1" :max="1" :step="0.01" />
                                <NumberField v-model="product.minFactor[1]" label="Lowest to" :min="0.1" :max="1" :step="0.01" />
                                <NumberField v-model="product.insultFactor" label="Insult under" :min="0" :max="1" :step="0.01" />
                                <TextField
                                    :model-value="(product.aliases ?? []).join(', ')" label="Words (comma)"
                                    @update:model-value="product.aliases = splitAliases($event)"
                                />
                            </div>
                            <DeleteButton @click="dealer.products.splice(index, 1)" />
                        </div>
                        <Button size="sm" variant="outline" class="self-start" @click="addProduct"><Plus class="size-3.5" /> Add product</Button>
                    </SettingsGroup>

                    <SettingsGroup title="Meet points">
                        <div v-for="(point, index) in dealer.meetPoints" :key="`m${index}`" class="flex items-end gap-2">
                            <div class="grid flex-1 grid-cols-4 gap-2">
                                <NumberField v-model="point.x" label="X" :step="0.1" />
                                <NumberField v-model="point.y" label="Y" :step="0.1" />
                                <NumberField v-model="point.z" label="Z" :step="0.1" />
                                <NumberField v-model="point.w" label="Heading" />
                            </div>
                            <DeleteButton @click="dealer.meetPoints.splice(index, 1)" />
                        </div>
                        <Button size="sm" variant="outline" class="self-start" @click="addPoint"><MapPin class="size-3.5" /> Add my position</Button>
                    </SettingsGroup>
                </section>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { computed, ref, watchEffect } from "vue";
import { BookUser, CardSim, Handshake, MapPin, Plus, Siren, Smartphone, UserRound } from "@lucide/vue";
import { Button, EmptyState, SelectMenu, Switch } from "@vezironi/veyra-ui";
import SettingRow from "@/components/SettingRow.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import SettingsGroup from "@/components/admin/SettingsGroup.vue";
import NumberField from "@/components/admin/NumberField.vue";
import TextField from "@/components/admin/TextField.vue";
import ItemList from "@/components/admin/settings/ItemList.vue";
import { fetchNui } from "@/utils/nui";

const props = defineProps<{ draft: any }>();

const paymentTypes = [
    { label: "Account", value: "account" },
    { label: "Item", value: "item" },
];

watchEffect(() => {
    if (!props.draft.list || Array.isArray(props.draft.list)) props.draft.list = {};
    if (!Array.isArray(props.draft.replyDelay)) props.draft.replyDelay = [3, 8];
    if (props.draft.vpnRiskPercent === undefined) props.draft.vpnRiskPercent = 15;
    if (props.draft.vpnMessageRiskPercent === undefined) props.draft.vpnMessageRiskPercent = 5;
    if (props.draft.phone && props.draft.phone.vpnPrice === undefined) props.draft.phone.vpnPrice = 250;
    if (props.draft.phone && props.draft.phone.vpnAccount === undefined) props.draft.phone.vpnAccount = "bank";
    if (props.draft.phone && props.draft.phone.vpnHours === undefined) props.draft.phone.vpnHours = 24;
    if (props.draft.phone && props.draft.phone.simUsedItem === undefined) props.draft.phone.simUsedItem = "hype_sim_card_used";
    if (props.draft.phone && props.draft.phone.simBurnedItem === undefined) props.draft.phone.simBurnedItem = "hype_sim_card_burned";
    if (props.draft.phone && props.draft.phone.simUsedAfter === undefined) props.draft.phone.simUsedAfter = 15;
    if (props.draft.phone && props.draft.phone.simBurnedAfter === undefined) props.draft.phone.simBurnedAfter = 40;
    if (props.draft.phone && props.draft.phone.simFreshMultiplier === undefined) props.draft.phone.simFreshMultiplier = 1;
    if (props.draft.phone && props.draft.phone.simUsedMultiplier === undefined) props.draft.phone.simUsedMultiplier = 1.5;
    if (props.draft.phone && props.draft.phone.simBurnedMultiplier === undefined) props.draft.phone.simBurnedMultiplier = 2.5;

    if (!props.draft.unlocks || Array.isArray(props.draft.unlocks)) props.draft.unlocks = {};
    const unlocks = props.draft.unlocks;
    if (!Array.isArray(unlocks.startContacts)) unlocks.startContacts = ["tony"];
    if (!Array.isArray(unlocks.rex)) unlocks.rex = [];
    if (!unlocks.doc || Array.isArray(unlocks.doc)) {
        unlocks.doc = { dealer: "doc", withdrawalTier: 2, pharmacyShop: "pharmacy", pharmacySpend: 1000, fromDealer: "vincent", fromDealerDeals: 5 };
    }
});

const ids = computed(() => Object.keys(props.draft.list ?? {}).sort());
const selected = ref<string | null>(null);
const dealer = computed(() => (selected.value ? props.draft.list[selected.value] : null));

watchEffect(() => {
    const current = dealer.value;
    if (!current) return;
    if (!Array.isArray(current.products)) current.products = [];
    if (!Array.isArray(current.meetPoints)) current.meetPoints = [];
    if (!current.crew || Array.isArray(current.crew)) current.crew = { count: 0, ped: "g_m_y_mexgoon_02", weapon: "WEAPON_PISTOL" };
    if (!current.purity || Array.isArray(current.purity)) current.purity = { min: 0, max: 0 };
    if (current.startRating === undefined) current.startRating = 3;
    if (current.area === undefined) current.area = "";
    if (current.number === undefined) current.number = "";
});

function add(id: string) {
    props.draft.list[id] = {
        name: id.charAt(0).toUpperCase() + id.slice(1),
        ped: "g_m_y_mexgoon_01",
        weapon: "WEAPON_PISTOL",
        patience: 3,
        products: [{ item: "hype_joint", basePrice: 120, minFactor: [0.7, 0.85], insultFactor: 0.5, aliases: ["joint"] }],
        meetPoints: [],
    };
}

function remove() {
    if (!selected.value) return;
    delete props.draft.list[selected.value];
    selected.value = null;
}

function toggleHours(always: boolean) {
    if (!dealer.value) return;
    if (always) delete dealer.value.hours;
    else dealer.value.hours = { from: 18, to: 6 };
}

function splitAliases(value: string | undefined) {
    return String(value ?? "").split(",").map((word) => word.trim()).filter(Boolean);
}

function addProduct() {
    dealer.value?.products.push({ item: "", basePrice: 100, minFactor: [0.7, 0.85], insultFactor: 0.5, aliases: [] });
}

async function addPoint() {
    const response = await fetchNui<{ x: number; y: number; z: number; w: number }>("admin:my-position", {}, { x: 0, y: 0, z: 0, w: 0 });
    if (!response.success || !response.data || !dealer.value) return;

    const round = (value: number) => Math.round(value * 100) / 100;
    const { x, y, z, w } = response.data;
    dealer.value.meetPoints.push({ x: round(x), y: round(y), z: round(z), w: round(w) });
}
</script>
