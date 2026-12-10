<template>
    <div class="flex flex-col gap-3">
        <SettingsCard
            title="Keys"
            :icon="Keyboard"
            description="Control ids from docs.fivem.net/docs/game-references/controls. The label is what the TextUI shows."
        >
            <div class="grid grid-cols-4 gap-3">
                <NumberField v-model="draft.keys.puff.control" label="Puff / sip control" :hint="t('admin_help_keys_puff')" :min="0" :max="400" />
                <TextField v-model="draft.keys.puff.label" label="Puff / sip label" :hint="t('admin_help_keys_puff_label')" />
                <NumberField v-model="draft.keys.drop.control" label="Drop control" :hint="t('admin_help_keys_drop')" :min="0" :max="400" />
                <TextField v-model="draft.keys.drop.label" label="Drop label" :hint="t('admin_help_keys_drop_label')" />
            </div>
        </SettingsCard>

        <SettingsCard title="Using" :icon="Cigarette" description="Where players can smoke or drink and what stops them.">
            <SettingRow label="Allow in vehicles" :description="t('admin_help_allow_vehicle')">
                <Switch v-model="draft.session.allowInVehicle" />
            </SettingRow>
            <SettingRow label="Stop on ragdoll" :description="t('admin_help_ragdoll')">
                <Switch v-model="draft.session.cancelOnRagdoll" />
            </SettingRow>
            <SettingRow label="Dropped item seconds" :description="t('admin_help_dropped_seconds')">
                <div class="w-24"><NumberField v-model="draft.session.droppedPropSeconds" :min="0" :max="300" /></div>
            </SettingRow>
        </SettingsCard>

        <SettingsCard title="Shops" :icon="Store" description="How players open a shop.">
            <SettingRow label="Use target" :description="t('admin_help_use_target')">
                <Switch v-model="draft.interaction.target" />
            </SettingRow>
            <div class="grid grid-cols-2 gap-3">
                <NumberField v-model="draft.interaction.distance" label="Open distance (m)" :hint="t('admin_help_open_distance')" :min="0.5" :max="10" :step="0.5" />
                <NumberField v-model="draft.interaction.maxDistance" label="Server check distance (m)" :hint="t('admin_help_max_distance')" :min="0.5" :max="30" :step="0.5" />
            </div>
        </SettingsCard>

        <SettingsCard title="Timing" :icon="Timer" description="How often bars update and get saved.">
            <div class="grid grid-cols-3 gap-3">
                <NumberField v-model="draft.tickSeconds" label="Bar update every (s)" :hint="t('admin_help_tick_seconds')" :min="5" :max="600" />
                <NumberField v-model="draft.saveMinutes" label="Save every (min)" :hint="t('admin_help_save_minutes')" :min="1" :max="60" />
                <NumberField v-model="draft.hudCommandSeconds" label="/addictions shows bars for (s)" :hint="t('admin_help_hud_seconds')" :min="1" :max="60" />
            </div>
        </SettingsCard>

        <SettingsCard title="Test kits" :icon="TestTube" description="Breathalyzer and drug test. They show recent use, not addiction.">
            <SettingsGroup title="Items & jobs">
                <TextField
                    :model-value="(draft.tests.jobs ?? []).join(', ')" label="Jobs that can test (comma separated)" :hint="t('admin_help_test_jobs')"
                    @update:model-value="draft.tests.jobs = String($event ?? '').split(',').map((job) => job.trim()).filter(Boolean)"
                />
                <div class="grid grid-cols-3 gap-3">
                    <TextField v-model="draft.tests.breathalyzerItem" label="Breathalyzer item" :hint="t('admin_help_test_breath_item')" />
                    <TextField v-model="draft.tests.drugTestItem" label="Drug test item" :hint="t('admin_help_test_drug_item')" />
                </div>
            </SettingsGroup>

            <SettingsGroup title="Taking the test">
                <div class="grid grid-cols-3 gap-3">
                    <NumberField v-model="draft.tests.consentSeconds" label="Time to do the test (s)" :hint="t('admin_help_test_seconds')" :min="3" :max="120" />
                    <NumberField v-model="draft.tests.blowSeconds" label="Breathalyzer: blow for (s)" :hint="t('admin_help_test_blow')" :min="1" :max="20" />
                    <NumberField v-model="draft.tests.swabSeconds" label="Drug test: swab for (s)" :hint="t('admin_help_test_swab')" :min="1" :max="20" />
                </div>
            </SettingsGroup>

            <SettingsGroup title="Results">
                <div class="grid grid-cols-3 gap-3">
                    <NumberField v-model="draft.tests.promillePerLevel" label="‰ per bar point of a sip" :hint="t('admin_help_test_promille')" :min="0" :max="1" :step="0.01" />
                    <NumberField v-model="draft.tests.promilleDecayPerMinute" label="‰ cleared per minute" :hint="t('admin_help_test_decay')" :min="0" :max="1" :step="0.005" />
                    <NumberField v-model="draft.tests.drugWindowMinutes" label="Drug test positive for (min)" :hint="t('admin_help_test_window')" :min="1" :max="1440" />
                </div>
            </SettingsGroup>
        </SettingsCard>

        <SettingsCard v-if="draft.phoneHack" title="Phone forensics" :icon="LaptopMinimal" :description="t('admin_help_phone_hack')">
            <template #actions><Switch v-model="draft.phoneHack.enabled" label="Enabled" /></template>

            <SettingsGroup title="Who and how hard">
                <TextField
                    :model-value="(draft.phoneHack.jobs ?? []).join(', ')" label="Jobs that can crack phones (comma separated)"
                    @update:model-value="draft.phoneHack.jobs = String($event ?? '').split(',').map((job) => job.trim()).filter(Boolean)"
                />
                <div class="grid grid-cols-4 gap-3">
                    <TextField v-model="draft.phoneHack.station" label="Station name (OS title bar)" />
                    <NumberField v-model="draft.phoneHack.lives" label="Wrong keys allowed" :min="1" :max="10" />
                    <NumberField v-model="draft.phoneHack.cooldownMinutes" label="Locked out after failing (min)" :min="0" :max="1440" />
                    <NumberField v-model="draft.phoneHack.minSeconds" label="Fastest possible crack (s)" :min="0" :max="300" />
                </div>
                <TextField
                    :model-value="(draft.phoneHack.stageSeconds ?? []).join(', ')" label="Seconds to type each bypass key (one per stage, comma separated)"
                    @update:model-value="draft.phoneHack.stageSeconds = String($event ?? '').split(',').map((value) => Number(value.trim())).filter((value) => value > 0)"
                />
            </SettingsGroup>

            <SettingsGroup title="Computer" hint="HYPE OS replaces the model's own screen texture, so it sits exactly in the glass. It changes EVERY object of that model, so pick one the map doesn't use elsewhere (default: Lester's laptop).">
                <div class="grid grid-cols-2 gap-3">
                    <TextField v-model="draft.phoneHack.monitor.model" label="Computer model" />
                    <TextField v-model="draft.phoneHack.monitor.keyboard" label="Keyboard model (empty = none)" />
                    <TextField v-model="draft.phoneHack.monitor.screenDict" label="Screen texture dictionary" />
                    <TextField v-model="draft.phoneHack.monitor.screenTexture" label="Screen texture name" />
                </div>
                <SettingRow label="Screen is on the model's front" description="Turn off when the monitor shows its back to the officer.">
                    <Switch v-model="draft.phoneHack.monitor.facesForward" />
                </SettingRow>
            </SettingsGroup>

            <SettingsGroup title="Computers" hint="Stand at the desk facing where the screen should be, then press Add monitor here.">
                <div v-for="(location, index) in draft.phoneHack.locations" :key="`hack${index}`" class="flex items-end gap-2">
                    <div class="grid flex-1 grid-cols-4 gap-2">
                        <NumberField v-model="location.x" label="X" :step="0.05" />
                        <NumberField v-model="location.y" label="Y" :step="0.05" />
                        <NumberField v-model="location.z" label="Z (desk top)" :step="0.01" />
                        <NumberField v-model="location.w" label="Heading (officer faces)" />
                    </div>
                    <DeleteButton @click="draft.phoneHack.locations.splice(index, 1)" />
                </div>
                <Button size="sm" variant="outline" class="self-start" @click="addComputer">
                    <MapPin class="size-3.5" /> Add monitor here
                </Button>
            </SettingsGroup>
        </SettingsCard>
    </div>
</template>

<script setup lang="ts">
import { t } from "@/stores/i18n";
import { watchEffect } from "vue";
import { Cigarette, Keyboard, LaptopMinimal, MapPin, Store, TestTube, Timer } from "@lucide/vue";
import { Button, Switch } from "@vezironi/veyra-ui";
import SettingRow from "@/components/SettingRow.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import SettingsGroup from "@/components/admin/SettingsGroup.vue";
import NumberField from "@/components/admin/NumberField.vue";
import TextField from "@/components/admin/TextField.vue";
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { fetchNui } from "@/utils/nui";

const props = defineProps<{ draft: any }>();

watchEffect(() => {
    if (!props.draft.phoneHack) {
        props.draft.phoneHack = { enabled: true, jobs: ["police", "sheriff"], station: "MRPD Forensics", lives: 5, stageSeconds: [9, 8, 7, 6], cooldownMinutes: 5, minSeconds: 10, locations: [] };
    }
    const hack = props.draft.phoneHack;
    if (!Array.isArray(hack.jobs)) hack.jobs = [];
    if (!Array.isArray(hack.locations)) hack.locations = [];
    if (!Array.isArray(hack.stageSeconds)) hack.stageSeconds = [9, 8, 7, 6];
    if (hack.station === undefined) hack.station = "MRPD Forensics";
    if (!hack.monitor || Array.isArray(hack.monitor) || !hack.monitor.screenDict) {
        hack.monitor = {
            model: "prop_laptop_lester2", screenDict: "prop_laptop_lester2", screenTexture: "script_rt_tvscreen",
            keyboard: "", facesForward: false,
        };
    }
});

async function addComputer() {
    const response = await fetchNui<{ x: number; y: number; z: number; w: number }>("admin:monitor-position", {}, { x: 0, y: 0, z: 0, w: 0 });
    if (!response.success || !response.data) return;

    const { x, y, z, w } = response.data;
    const round = (value: number) => Math.round(value * 100) / 100;
    props.draft.phoneHack.locations.push({ x: round(x), y: round(y), z: Math.round(z * 1000) / 1000, w: round(w) });
}
</script>
