<template>
    <div class="flex flex-col gap-3">
        <SettingsCard
            v-for="(id, index) in ids"
            :key="id"
            :title="capitalize(id)"
            :description="t('admin_help_shop_enabled')"
            :default-open="index === 0"
        >
            <template #actions>
                <Switch v-model="draft[id].enabled" label="Enabled" />
            </template>

            <SettingsGroup title="Basics">
                <div class="grid grid-cols-3 gap-3">
                    <TextField v-model="draft[id].label" label="Name (locale key)" :hint="t('admin_help_label_key')" />
                    <SelectField v-model="draft[id].account" :options="accounts" label="Pays with" :hint="t('admin_help_shop_account')" />
                    <TextField v-model="draft[id].ped" label="Shopkeeper ped (empty = none)" :hint="t('admin_help_shop_ped')" />
                </div>

                <div v-if="draft[id].blip" class="grid grid-cols-3 gap-3">
                    <NumberField v-model="draft[id].blip.sprite" label="Blip sprite" :hint="t('admin_help_blip_sprite')" :min="0" :max="1000" />
                    <NumberField v-model="draft[id].blip.color" label="Blip colour" :hint="t('admin_help_blip_color')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].blip.scale" label="Blip scale" :hint="t('admin_help_blip_scale')" :min="0.1" :max="3" :step="0.1" />
                </div>
            </SettingsGroup>

            <SettingsGroup title="NPC dialog & haggling" :hint="t('admin_help_shop_dialog')">
                <div class="flex items-end gap-3">
                    <Switch v-model="draft[id].dialog" label="NPC dialog + haggling" />
                    <div v-if="draft[id].dialog" class="flex-1"><TextField v-model="draft[id].npcName" label="Shopkeeper name" /></div>
                </div>

                <template v-if="draft[id].dialog && draft[id].haggle">
                    <div class="grid grid-cols-5 gap-3">
                        <NumberField v-model="draft[id].haggle.patience" label="Patience" :min="1" :max="10" />
                        <NumberField v-model="draft[id].haggle.minFactor[0]" label="Lowest price min" :min="0.1" :max="1" :step="0.05" />
                        <NumberField v-model="draft[id].haggle.minFactor[1]" label="Lowest price max" :min="0.1" :max="1" :step="0.05" />
                        <NumberField v-model="draft[id].haggle.insultFactor" label="Insult under" :min="0" :max="1" :step="0.05" />
                        <NumberField v-model="draft[id].haggle.cooldownMinutes" label="Fed up (minutes)" :min="0" :max="120" />
                    </div>
                    <p class="-mt-1 text-xs text-text-faint">{{ t('admin_help_shop_haggle') }}</p>
                </template>
            </SettingsGroup>

            <SettingsGroup v-if="draft[id].dialog" title="Checkup" :hint="t('admin_help_shop_checkup')">
                <Switch :model-value="!!draft[id].checkup" label="Examine the player before selling medicine" @update:model-value="toggleCheckup(id, $event)" />
                <div v-if="draft[id].checkup" class="grid grid-cols-3 gap-3">
                    <NumberField v-model="draft[id].checkup.price" label="Fee" :min="0" :max="100000" />
                    <NumberField v-model="draft[id].checkup.seconds" label="Duration (seconds)" :min="1" :max="30" />
                    <NumberField v-model="draft[id].checkup.wrongChance" label="Wrong medicine chance" :min="0" :max="1" :step="0.05" />
                </div>
            </SettingsGroup>

            <SettingsGroup title="Items" :hint="t('admin_help_shop_items')">
                <div v-for="(row, rowIndex) in draft[id].items" :key="`i${rowIndex}`" class="flex items-end gap-2">
                    <div class="flex-1"><TextField v-model="row.item" label="Item" /></div>
                    <div class="w-32"><NumberField v-model="row.price" label="Price" :min="0" /></div>
                    <div v-if="draft[id].dialog" class="w-28"><TextField v-model="row.group" label="Group" /></div>
                    <DeleteButton @click="draft[id].items.splice(rowIndex, 1)" />
                </div>
                <Button size="sm" variant="outline" class="self-start" @click="draft[id].items.push({ item: '', price: 0 })">
                    <Plus class="size-3.5" /> Add item
                </Button>
            </SettingsGroup>

            <SettingsGroup title="Locations">
                <div v-for="(location, rowIndex) in draft[id].locations" :key="`l${rowIndex}`" class="flex items-end gap-2">
                    <div class="grid flex-1 grid-cols-4 gap-2">
                        <NumberField v-model="location.x" label="X" :step="0.1" />
                        <NumberField v-model="location.y" label="Y" :step="0.1" />
                        <NumberField v-model="location.z" label="Z" :step="0.1" />
                        <NumberField v-model="location.w" label="Heading" />
                    </div>
                    <DeleteButton @click="draft[id].locations.splice(rowIndex, 1)" />
                </div>
                <Button size="sm" variant="outline" class="self-start" @click="addLocation(id)">
                    <MapPin class="size-3.5" /> Add my position
                </Button>
            </SettingsGroup>
        </SettingsCard>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { computed, watchEffect } from "vue";
import { MapPin, Plus } from "@lucide/vue";
import { Button, Switch } from "@vezironi/veyra-ui";
import SelectField from "@/components/admin/SelectField.vue";
import NumberField from "@/components/admin/NumberField.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import SettingsGroup from "@/components/admin/SettingsGroup.vue";
import TextField from "@/components/admin/TextField.vue";
import { fetchNui } from "@/utils/nui";

const props = defineProps<{ draft: any }>();

const accounts = [
    { label: "Cash", value: "cash" },
    { label: "Bank", value: "bank" },
];

const ids = computed(() => Object.keys(props.draft ?? {}).sort());
const capitalize = (id: string) => id.charAt(0).toUpperCase() + id.slice(1);

watchEffect(() => {
    for (const id of ids.value) {
        const shop = props.draft[id];
        if (!Array.isArray(shop.items)) shop.items = [];
        if (!Array.isArray(shop.locations)) shop.locations = [];
        if (shop.dialog && !shop.haggle) shop.haggle = { patience: 3, minFactor: [0.75, 0.9], insultFactor: 0.5, cooldownMinutes: 5 };
        if (shop.haggle && !Array.isArray(shop.haggle.minFactor)) shop.haggle.minFactor = [0.75, 0.9];
    }
});

function toggleCheckup(id: string, on: boolean) {
    if (on) props.draft[id].checkup = { price: 50, seconds: 5, wrongChance: 0.3 };
    else delete props.draft[id].checkup;
}

async function addLocation(id: string) {
    const response = await fetchNui<{ x: number; y: number; z: number; w: number }>("admin:my-position", {}, { x: 0, y: 0, z: 0, w: 0 });
    if (!response.success || !response.data) return;

    const { x, y, z, w } = response.data;
    const round = (value: number) => Math.round(value * 100) / 100;
    props.draft[id].locations.push({ x: round(x), y: round(y), z: round(z), w: round(w) });
}
</script>
