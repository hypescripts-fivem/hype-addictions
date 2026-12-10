<template>
    <div class="flex flex-col gap-3">
        <SettingsCard
            v-for="(id, index) in ids"
            :key="id"
            :title="capitalize(id)"
            :icon="FlaskConical"
            description="Addiction bar, withdrawal, overdose and the effects of each stage."
            :default-open="index === 0"
        >
            <SettingsGroup title="Addiction">
                <div class="grid grid-cols-4 gap-3">
                    <TextField v-model="draft[id].label" label="Name (locale key)" :hint="t('admin_help_label_key')" />
                    <NumberField v-model="draft[id].puffsToAddict" label="Puffs to get addicted" :hint="t('admin_help_puffs_to_addict')" :min="1" :max="1000" />
                    <NumberField v-model="draft[id].startLevel" label="Bar when addicted (%)" :hint="t('admin_help_start_level')" :min="0" :max="100" />
                    <NumberField
                        :model-value="Math.round(draft[id].decayPerMinute * 30 * 100) / 100" label="Bar drain (% per 30 min)" :hint="t('admin_help_decay')"
                        :min="0"
                        :max="100"
                        :step="0.5"
                        @update:model-value="draft[id].decayPerMinute = ($event ?? 0) / 30"
                    />
                </div>
            </SettingsGroup>

            <SettingsGroup title="Withdrawal">
                <div class="grid grid-cols-4 gap-3">
                    <NumberField v-model="draft[id].withdrawalBelow" label="Starts below (%)" :hint="t('admin_help_withdrawal_below')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].withdrawalTiers[0]" label="Tier 1 below (%)" :hint="t('admin_help_tier1')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].withdrawalTiers[1]" label="Tier 2 below (%)" :hint="t('admin_help_tier2')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].withdrawalTiers[2]" label="Tier 3 below (%)" :hint="t('admin_help_tier3')" :min="0" :max="100" />
                </div>
            </SettingsGroup>

            <SettingsGroup title="Overdose">
                <div class="grid grid-cols-3 gap-3">
                    <NumberField v-model="draft[id].satietyAt" label="Builds up above bar (%)" :hint="t('admin_help_satiety')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].excessDecayPerMinute" label="Build-up fades per min" :hint="t('admin_help_excess_decay')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].overdoseAbove" label="Effects above build-up" :hint="t('admin_help_overdose_above')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].blackoutAt" label="Passes out at build-up" :hint="t('admin_help_blackout_at')" :min="1" :max="100" />
                    <NumberField v-model="draft[id].excessAfterBlackout" label="Build-up after waking" :hint="t('admin_help_after_blackout')" :min="0" :max="100" />
                    <NumberField v-model="draft[id].blackoutSeconds" label="Passed out for (s)" :hint="t('admin_help_blackout_seconds')" :min="1" :max="600" />
                </div>
            </SettingsGroup>

            <SettingsGroup v-if="draft[id].effects" title="Effects" :icon="Sparkles" :hint="t('admin_help_fx_section')">
                <div class="flex gap-4">
                    <div class="flex w-44 shrink-0 flex-col gap-1">
                        <button
                            v-for="stage in stages"
                            :key="stage.id"
                            type="button"
                            :class="['stage-tab', { active: stageOf(id) === stage.id }]"
                            @click="selectedStage[id] = stage.id"
                        >
                            {{ stage.label }}
                        </button>
                    </div>

                    <div class="min-w-0 flex-1 rounded-xl border border-border bg-bg-inset p-3">
                        <EffectStageEditor
                            :key="`${id}:${stageOf(id)}`"
                            :stage="draft[id].effects[stageOf(id)]"
                            :kind="stageOf(id) === 'blackout' ? 'blackout' : 'stage'"
                            :presets="admin.presets"
                            :title="`${id} · ${stages.find((stage) => stage.id === stageOf(id))?.label}`"
                        />
                    </div>
                </div>
            </SettingsGroup>
        </SettingsCard>
    </div>
</template>

<script setup lang="ts">
import { t } from "@/stores/i18n";
import { computed, reactive, watchEffect } from "vue";
import { FlaskConical, Sparkles } from "@lucide/vue";
import NumberField from "@/components/admin/NumberField.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import SettingsGroup from "@/components/admin/SettingsGroup.vue";
import TextField from "@/components/admin/TextField.vue";
import EffectStageEditor from "@/components/admin/settings/EffectStageEditor.vue";
import { useAdminStore } from "@/stores/admin";

const props = defineProps<{ draft: any }>();
const admin = useAdminStore();
const ids = computed(() => Object.keys(props.draft ?? {}).sort());
const capitalize = (id: string) => id.charAt(0).toUpperCase() + id.slice(1);

const stages = [
    { id: "withdrawal1", label: "Withdrawal 1" },
    { id: "withdrawal2", label: "Withdrawal 2" },
    { id: "withdrawal3", label: "Withdrawal 3" },
    { id: "overdose", label: "Overdose" },
    { id: "blackout", label: "Passing out" },
];

const selectedStage = reactive<Record<string, string>>({});
const stageOf = (id: string) => selectedStage[id] ?? "withdrawal1";

watchEffect(() => {
    for (const id of ids.value) {
        const fallback = admin.defaults?.substances?.[id]?.effects;
        if (!fallback) continue;
        if (!props.draft[id].effects || Array.isArray(props.draft[id].effects)) props.draft[id].effects = {};
        for (const stage of stages) {
            if (!props.draft[id].effects[stage.id]) props.draft[id].effects[stage.id] = JSON.parse(JSON.stringify(fallback[stage.id]));
        }
    }
});
</script>

<style scoped>
.stage-tab {
    border-radius: 8px;
    padding: 7px 10px;
    text-align: left;
    font-size: 12px;
    color: var(--color-text-muted);
    border: 1px solid transparent;
}

.stage-tab:hover {
    background: var(--color-bg-muted);
}

.stage-tab.active {
    border-color: var(--color-border);
    background: var(--color-bg-muted);
    color: var(--color-text-primary);
    font-weight: 600;
}
</style>
