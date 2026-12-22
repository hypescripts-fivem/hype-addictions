<template>
    <div class="flex flex-col gap-3">
        <div class="fx-row">
            <div class="grid flex-1 grid-cols-2 gap-3">
                <PresetSelect v-model="stage.screen" :options="screenOptions" label="Screen effect" :hint="t('admin_help_fx_screen')" placeholder="e.g. DrugsMichaelAliensFight" />
                <NumberField v-if="kind === 'blackout'" v-model="stage.screenSeconds" label="Plays for (s)" :hint="t('admin_help_fx_screen_seconds')" :min="0" :max="60" />
            </div>
            <PreviewButton v-if="kind === 'stage'" :disabled="!stage.screen" @click="run('screen', 'screen', { name: stage.screen, looped: true }, 'Screen effect')" />
        </div>
        <p v-if="errors.screen" class="fx-error">{{ errors.screen }}</p>

        <template v-if="kind === 'stage'">
            <div class="fx-row">
                <div class="grid flex-1 grid-cols-2 gap-3">
                    <PresetSelect v-model="stage.timecycle.name" :options="timecycleOptions" label="Colour filter" :hint="t('admin_help_fx_timecycle')" placeholder="e.g. drug_flying_base" />
                    <NumberField v-model="stage.timecycle.strength" label="Filter strength (0-1)" :hint="t('admin_help_fx_strength')" :min="0" :max="1" :step="0.05" />
                </div>
                <PreviewButton :disabled="!stage.timecycle.name" @click="run('timecycle', 'timecycle', stage.timecycle, 'Colour filter')" />
            </div>
            <p v-if="errors.timecycle" class="fx-error">{{ errors.timecycle }}</p>
        </template>

        <div class="fx-row">
            <div class="flex flex-1 flex-col gap-3">
                <div class="grid grid-cols-4 gap-3">
                    <div class="col-span-2">
                        <SelectField :model-value="animChoice" :options="animOptions" label="Animation" :hint="t(kind === 'blackout' ? 'admin_help_fx_blackout_anim' : 'admin_help_fx_anim')" @update:model-value="pickAnim" />
                    </div>
                    <NumberField v-if="stage.anim.dict" v-model="stage.anim.seconds" label="Plays for (s)" :hint="t('admin_help_fx_anim_seconds')" :min="1" :max="60" />
                </div>
                <div v-if="animCustom" class="grid grid-cols-4 gap-3">
                    <div class="col-span-2"><TextField v-model="stage.anim.dict" label="Animation dictionary" :hint="t('admin_help_anim_dict')" /></div>
                    <TextField v-model="stage.anim.clip" label="Animation clip" :hint="t('admin_help_anim_clip')" />
                    <NumberField v-model="stage.anim.flag" label="Animation flag" :hint="t('admin_help_anim_flag')" :min="0" :max="65535" />
                </div>
                <div v-if="kind === 'stage' && stage.anim.dict" class="grid grid-cols-4 gap-3">
                    <NumberField v-model="stage.anim.every[0]" label="Plays every, from (s)" :hint="t('admin_help_fx_every_min')" :min="10" :max="3600" />
                    <NumberField v-model="stage.anim.every[1]" label="Plays every, to (s)" :hint="t('admin_help_fx_every_max')" :min="10" :max="3600" />
                </div>
            </div>
            <PreviewButton :disabled="!stage.anim.dict" @click="run('anim', 'anim', stage.anim, 'Animation')" />
        </div>
        <p v-if="errors.anim" class="fx-error">{{ errors.anim }}</p>

        <template v-if="kind === 'stage'">
            <div class="fx-row">
                <div class="grid flex-1 grid-cols-2 gap-3">
                    <PresetSelect v-model="stage.walk" :options="walkOptions" label="Walk" :hint="t('admin_help_fx_walk')" placeholder="e.g. move_m@drunk@verydrunk" />
                </div>
                <PreviewButton :disabled="!stage.walk" @click="run('walk', 'walk', { name: stage.walk }, 'Walk')" />
            </div>
            <p v-if="errors.walk" class="fx-error">{{ errors.walk }}</p>

            <div class="fx-row">
                <div class="grid flex-1 grid-cols-2 gap-3">
                    <PresetSelect v-model="stage.shake.type" :options="shakeOptions" :allow-none="false" label="Camera shake" :hint="t('admin_help_fx_shake')" placeholder="e.g. DRUNK_SHAKE" />
                    <NumberField v-model="stage.shake.amplitude" label="Shake strength (0 = off)" :hint="t('admin_help_fx_amplitude')" :min="0" :max="5" :step="0.1" />
                </div>
                <PreviewButton :disabled="!stage.shake.type || !stage.shake.amplitude" @click="run('shake', 'shake', stage.shake, 'Camera shake')" />
            </div>
            <p v-if="errors.shake" class="fx-error">{{ errors.shake }}</p>

            <div class="grid grid-cols-4 gap-3">
                <NumberField v-model="stage.falls[0]" label="Falls every, from (s)" :hint="t('admin_help_fx_falls_min')" :min="0" :max="3600" />
                <NumberField v-model="stage.falls[1]" label="Falls every, to (s, 0 = never)" :hint="t('admin_help_fx_falls_max')" :min="0" :max="3600" />
            </div>
        </template>

        <div class="flex items-center gap-3 border-t border-border pt-3">
            <Button size="sm" variant="solid" @click="run('all', kind === 'stage' ? 'stage' : 'blackout', stage, `${title}: everything`)">
                <Play class="size-3.5" /> Preview all together
            </Button>
            <span class="text-xs text-text-faint">{{ t('admin_help_fx_preview') }}</span>
        </div>
        <p v-if="errors.all" class="fx-error">{{ errors.all }}</p>
    </div>
</template>

<script setup lang="ts">
import { computed, defineComponent, h, reactive, ref } from "vue";
import { Play } from "@lucide/vue";
import { Button } from "@vezironi/veyra-ui";
import SelectField from "@/components/admin/SelectField.vue";
import NumberField from "@/components/admin/NumberField.vue";
import TextField from "@/components/admin/TextField.vue";
import PresetSelect from "@/components/admin/settings/PresetSelect.vue";
import { t } from "@/stores/i18n";
import { useAdminStore, type EffectPresets, type PreviewKind } from "@/stores/admin";

const props = defineProps<{
    stage: any;
    kind: "stage" | "blackout";
    presets: EffectPresets;
    title: string;
}>();

const admin = useAdminStore();

const PreviewButton = defineComponent({
    props: { disabled: Boolean },
    emits: ["click"],
    setup(buttonProps, { emit }) {
        return () => h(Button, { size: "sm", variant: "outline", class: "mt-5 shrink-0", disabled: buttonProps.disabled || !!admin.previewing, onClick: () => emit("click") },
            () => [h(Play, { class: "size-3.5" }), " Preview"]);
    },
});

const screenOptions = computed(() => props.presets.screens
    .filter((screen) => props.kind === "blackout" || screen.looped)
    .map((screen) => ({ label: screen.label, value: screen.name })));
const timecycleOptions = computed(() => props.presets.timecycles.map((item) => ({ label: item.label, value: item.name })));
const walkOptions = computed(() => props.presets.walks.map((item) => ({ label: item.label, value: item.name })));
const shakeOptions = computed(() => props.presets.shakes.map((item) => ({ label: item.label, value: item.name })));

const NONE = "__none__";
const CUSTOM = "__custom__";
const animOptions = computed(() => [
    { label: "None", value: NONE },
    ...props.presets.anims.map((anim, index) => ({ label: anim.label, value: String(index) })),
    { label: "Custom…", value: CUSTOM },
]);
const presetIndex = computed(() => props.presets.anims.findIndex((anim) => anim.dict === props.stage.anim.dict && anim.clip === props.stage.anim.clip));
const forcedCustom = ref(false);
const animCustom = computed(() => forcedCustom.value || (!!props.stage.anim.dict && presetIndex.value < 0));
const animChoice = computed(() => {
    if (animCustom.value) return CUSTOM;
    if (!props.stage.anim.dict) return NONE;
    return String(presetIndex.value);
});

function pickAnim(value: string | undefined) {
    const anim = props.stage.anim;
    forcedCustom.value = value === CUSTOM;
    if (value === CUSTOM) return;

    if (!value || value === NONE) {
        anim.dict = "";
        anim.clip = "";
        return;
    }

    const preset = props.presets.anims[Number(value)];
    if (!preset) return;
    anim.dict = preset.dict;
    anim.clip = preset.clip;
    anim.flag = preset.flag;
    anim.seconds = preset.seconds;
}

const errors = reactive<Record<string, string | null>>({});

async function run(row: string, previewKind: PreviewKind, effect: unknown, label: string) {
    for (const key of Object.keys(errors)) errors[key] = null;
    errors[row] = await admin.preview(previewKind, effect, label);
}
</script>

<style scoped>
.fx-row {
    display: flex;
    align-items: flex-start;
    gap: 12px;
}

.fx-error {
    margin-top: -4px;
    font-size: 12px;
    color: var(--color-danger, #f87171);
}
</style>
