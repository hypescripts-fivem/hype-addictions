<template>
    <div class="flex gap-4">
        <ItemList v-model="selected" :items="items" :tag="(item) => draft[item]?.kind ?? ''" @add="add" />

        <div class="min-w-0 flex-1">
            <EmptyState v-if="!medicine" title="Pick a medicine" description="Or add a new one on the left." :icon="Pill" />

            <div v-else class="flex flex-col gap-3">
                <SettingsCard :title="selected ?? ''" :icon="Pill" description="Its type, the addiction it treats and its name." :collapsible="false">
                    <template #actions>
                        <DeleteButton label="Delete" @click="remove" />
                    </template>

                    <div class="grid grid-cols-3 gap-3">
                        <SelectMenu v-model="medicine.kind" :options="kinds" label="Type" :hint="t('admin_help_kind')" size="sm" />
                        <SelectMenu v-model="medicine.substance" :options="substances" label="Treats" :hint="t('admin_help_treats')" size="sm" />
                        <TextField v-model="medicine.label" label="Name (locale key)" :hint="t('admin_help_label_key')" />
                    </div>
                </SettingsCard>

                <SettingsCard
                    title="Treatment"
                    :icon="Stethoscope"
                    :description="medicine.kind === 'legal' ? 'A course of doses that slowly ends the addiction.' : 'Works at once, with a chance of side effects.'"
                    :collapsible="false"
                >
                    <template v-if="medicine.kind === 'legal' && medicine.legal">
                        <p class="text-xs text-text-faint">
                            One dose per step. The next dose must come between the two gaps of online time, or the treatment starts over.
                        </p>
                        <div class="grid grid-cols-3 gap-3">
                            <NumberField v-model="medicine.legal.doses" label="Doses to cure" :hint="t('admin_help_doses')" :min="1" :max="20" />
                            <NumberField v-model="medicine.legal.minGapMinutes" label="Min gap (online min)" :hint="t('admin_help_min_gap')" :min="0" />
                            <NumberField v-model="medicine.legal.maxGapMinutes" label="Max gap (online min)" :hint="t('admin_help_max_gap')" :min="1" />
                        </div>

                        <p class="text-xs font-medium text-text-muted">Withdrawal strength after each dose (1 = full, 0 = none)</p>
                        <div class="flex flex-wrap items-end gap-2">
                            <div v-for="(_, index) in medicine.legal.intensity" :key="index" class="flex items-end gap-1">
                                <div class="w-24">
                                    <NumberField v-model="medicine.legal.intensity[index]" :label="`After dose ${Number(index) + 1}`" :min="0" :max="1" :step="0.01" />
                                </div>
                                <DeleteButton @click="medicine.legal.intensity.splice(index, 1)" />
                            </div>
                            <Button size="sm" variant="outline" @click="medicine.legal.intensity.push(0.5)"><Plus class="size-3.5" /> Add</Button>
                        </div>
                    </template>

                    <div v-else class="w-64">
                        <NumberField
                            :model-value="Math.round((medicine.sideEffectChance ?? 0) * 100)" label="Side effect chance (%)" :hint="t('admin_help_side_effect')"
                            :min="0"
                            :max="100"
                            @update:model-value="medicine.sideEffectChance = ($event ?? 0) / 100"
                        />
                    </div>
                </SettingsCard>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { computed, ref, watch } from "vue";
import { Pill, Plus, Stethoscope } from "@lucide/vue";
import { Button, EmptyState, SelectMenu } from "@vezironi/veyra-ui";
import NumberField from "@/components/admin/NumberField.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import TextField from "@/components/admin/TextField.vue";
import ItemList from "@/components/admin/settings/ItemList.vue";
import { useAdminStore } from "@/stores/admin";

const props = defineProps<{ draft: any }>();
const admin = useAdminStore();

const kinds = [
    { label: "Legal (pharmacy, slow)", value: "legal" },
    { label: "Illegal (instant, risky)", value: "illegal" },
];

const substances = computed(() => Object.keys(admin.settings?.substances ?? {}).sort().map((id) => ({ label: id, value: id })));
const items = computed(() => Object.keys(props.draft ?? {}).sort());
const selected = ref<string | null>(null);
const medicine = computed(() => (selected.value ? props.draft[selected.value] : null));

watch(() => [selected.value, medicine.value?.kind], () => {
    const current = medicine.value;
    if (!current) return;

    if (current.kind === "legal") {
        current.legal ??= { doses: 3, minGapMinutes: 30, maxGapMinutes: 180, intensity: [0.66, 0.33] };
        if (!Array.isArray(current.legal.intensity)) current.legal.intensity = [];
        delete current.sideEffectChance;
    } else {
        current.sideEffectChance ??= 0.35;
        delete current.legal;
    }
}, { immediate: true });

function add(name: string) {
    props.draft[name] = {
        substance: substances.value[0]?.value ?? "weed",
        kind: "legal",
        label: `item_${name}`,
        legal: { doses: 3, minGapMinutes: 30, maxGapMinutes: 180, intensity: [0.66, 0.33] },
    };
}

function remove() {
    if (!selected.value) return;
    delete props.draft[selected.value];
    selected.value = null;
}
</script>
