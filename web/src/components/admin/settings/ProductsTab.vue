<template>
    <div class="flex gap-4">
        <ItemList v-model="selected" :items="items" :tag="(item) => draft[item]?.kind ?? ''" @add="add" />

        <div class="min-w-0 flex-1">
            <EmptyState v-if="!product" title="Pick a product" description="Or add a new one on the left." :icon="Package" />

            <div v-else class="flex flex-col gap-3">
                <SettingsCard :title="selected ?? ''" :icon="Package" description="What it is, which addiction it feeds and its name." :collapsible="false">
                    <template #actions>
                        <DeleteButton label="Delete" @click="remove" />
                    </template>

                    <div class="grid grid-cols-3 gap-3">
                        <SelectMenu v-model="product.kind" :options="kinds" label="Type" :hint="t('admin_help_kind')" size="sm" />
                        <SelectMenu v-model="product.substance" :options="substances" label="Substance" :hint="t('admin_help_substance')" size="sm" />
                        <TextField v-model="product.label" label="Name (locale key)" :hint="t('admin_help_label_key')" />
                    </div>
                    <p class="-mt-2 text-xs text-text-faint">{{ kindHelp[product.kind] }}</p>
                </SettingsCard>

                <SettingsCard title="Using" :icon="Timer" description="How long one use takes and what it uses up or gives.">
                    <div class="grid grid-cols-4 gap-3">
                        <NumberField v-if="usesSession" v-model="product.puffs" label="Puffs / sips" :hint="t('admin_help_puffs')" :min="1" :max="100" />
                        <NumberField v-model="product.puffMs" label="One puff takes (ms)" :hint="t('admin_help_puff_ms')" :min="250" :max="30000" :step="250" />
                        <NumberField v-if="!usesSession" v-model="product.useMs" label="Animation length (ms)" :hint="t('admin_help_use_ms')" :min="0" :max="30000" :step="250" />
                        <TextField v-if="product.kind === 'tool' || product.kind === 'grinder'" v-model="product.consumes" label="Uses up item" :hint="t('admin_help_consumes')" />
                        <NumberField v-if="product.kind === 'edible'" v-model="product.delaySeconds" label="Kicks in after (s)" :hint="t('admin_help_delay')" :min="0" :max="600" />
                    </div>

                    <div v-if="product.kind === 'grinder'" class="grid grid-cols-4 gap-3">
                        <TextField v-model="product.produces.item" label="Gives item" :hint="t('admin_help_produces')" />
                        <NumberField v-model="product.produces.count" label="Amount" :hint="t('admin_help_produces_count')" :min="1" :max="100" />
                    </div>
                </SettingsCard>

                <SettingsCard title="Per puff / sip / edible" :icon="Activity" description="How much one use adds to the addiction, the bar and the overdose build-up.">
                    <div class="grid grid-cols-3 gap-3">
                        <NumberField v-model="product.gain.puffs" label="Counts as puffs (addiction)" :hint="t('admin_help_gain_puffs')" :min="0" :max="100" />
                        <NumberField v-model="product.gain.level" label="Fills the bar by (%)" :hint="t('admin_help_gain_level')" :min="0" :max="100" :step="0.5" />
                        <NumberField v-model="product.gain.excess" label="Overdose build-up" :hint="t('admin_help_gain_excess')" :min="0" :max="100" :step="0.5" />
                    </div>
                </SettingsCard>

                <SettingsCard title="Look" :icon="Eye" description="Animation and props while it is used.">
                    <VisualEditor :visual="product.fallback" title="Look without bzzz_weeditems (GTA props)" />

                    <SettingRow label="bzzz_weeditems look" :description="t('admin_help_bzzz')">
                        <Switch :model-value="!!product.bzzz" @update:model-value="toggleBzzz" />
                    </SettingRow>
                    <VisualEditor v-if="product.bzzz" :visual="product.bzzz" title="Look with bzzz_weeditems" />
                </SettingsCard>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { computed, ref, watch } from "vue";
import { Activity, Eye, Package, Timer } from "@lucide/vue";
import { EmptyState, SelectMenu, Switch } from "@vezironi/veyra-ui";
import SettingRow from "@/components/SettingRow.vue";
import NumberField from "@/components/admin/NumberField.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import TextField from "@/components/admin/TextField.vue";
import ItemList from "@/components/admin/settings/ItemList.vue";
import VisualEditor from "@/components/admin/settings/VisualEditor.vue";
import { useAdminStore } from "@/stores/admin";

const props = defineProps<{ draft: any }>();
const admin = useAdminStore();

const kinds = [
    { label: "Single use (joint, bottle)", value: "single" },
    { label: "Tool (bong, pipe, vaporizer)", value: "tool" },
    { label: "Edible", value: "edible" },
    { label: "Grinder", value: "grinder" },
];

const kindHelp: Record<string, string> = {
    single: "Used up when the player starts; dropping it halfway throws it away.",
    tool: "Stays in the inventory and uses up one 'Uses up item' per session.",
    edible: "Eaten in one go; the effect kicks in after the delay.",
    grinder: "Turns 'Uses up item' into 'Gives item'. No effect on the bar.",
};

const substances = computed(() => Object.keys(admin.settings?.substances ?? {}).sort().map((id) => ({ label: id, value: id })));
const items = computed(() => Object.keys(props.draft ?? {}).sort());
const selected = ref<string | null>(null);
const product = computed(() => (selected.value ? props.draft[selected.value] : null));
const usesSession = computed(() => product.value?.kind === "single" || product.value?.kind === "tool");

watch(() => product.value?.kind, (kind) => {
    const current = product.value;
    if (!current) return;
    if ((kind === "single" || kind === "tool") && !current.puffs) current.puffs = 10;
    if (kind === "grinder" && !current.produces) current.produces = { item: "", count: 1 };
    if (kind === "edible" && current.delaySeconds === undefined) current.delaySeconds = 60;
});

function add(name: string) {
    props.draft[name] = {
        substance: substances.value[0]?.value ?? "weed",
        kind: "single",
        label: `item_${name}`,
        puffs: 10,
        puffMs: 2500,
        gain: { puffs: 1, level: 2, excess: 8 },
        fallback: { anim: { dict: "amb@world_human_aa_smoke@male@idle_a", clip: "idle_c", flag: 49 }, props: [] },
    };
}

function remove() {
    if (!selected.value) return;
    delete props.draft[selected.value];
    selected.value = null;
}

function toggleBzzz(on: boolean) {
    if (!product.value) return;
    if (on) product.value.bzzz = JSON.parse(JSON.stringify(product.value.fallback));
    else delete product.value.bzzz;
}
</script>
