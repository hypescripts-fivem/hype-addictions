<template>
    <div class="flex flex-col gap-3 rounded-xl border border-border bg-bg-inset p-3">
        <p class="text-xs font-medium text-text-muted">{{ title }}</p>
        <div class="grid grid-cols-3 gap-3">
            <TextField v-model="visual.anim.dict" label="Animation dictionary" :hint="t('admin_help_anim_dict')" />
            <TextField v-model="visual.anim.clip" label="Animation clip" :hint="t('admin_help_anim_clip')" />
            <NumberField v-model="visual.anim.flag" label="Animation flag" :hint="t('admin_help_anim_flag')" :min="0" :max="65535" />
        </div>

        <p v-if="visual.props.length" class="-mb-1 text-[10px] text-text-faint">{{ t('admin_help_bone') }}</p>
        <div v-for="(prop, index) in visual.props" :key="index" class="flex flex-col gap-2 rounded-lg border border-border p-2">
            <div class="flex items-end gap-2">
                <div class="flex-1"><TextField v-model="prop.model" :label="`Prop ${Number(index) + 1} model`" /></div>
                <div class="w-28"><NumberField v-model="prop.bone" label="Bone" :min="0" /></div>
                <DeleteButton @click="visual.props.splice(index, 1)" />
            </div>
            <div class="grid grid-cols-6 gap-2">
                <NumberField v-model="prop.pos.x" label="Pos X" :step="0.01" />
                <NumberField v-model="prop.pos.y" label="Pos Y" :step="0.01" />
                <NumberField v-model="prop.pos.z" label="Pos Z" :step="0.01" />
                <NumberField v-model="prop.rot.x" label="Rot X" />
                <NumberField v-model="prop.rot.y" label="Rot Y" />
                <NumberField v-model="prop.rot.z" label="Rot Z" />
            </div>
        </div>

        <Button v-if="visual.props.length < 4" size="sm" variant="outline" class="self-start" @click="addProp">
            <Plus class="size-3.5" /> Add prop
        </Button>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { Plus } from "@lucide/vue";
import { Button } from "@vezironi/veyra-ui";
import NumberField from "@/components/admin/NumberField.vue";
import TextField from "@/components/admin/TextField.vue";

const props = defineProps<{ visual: any; title: string }>();

if (!Array.isArray(props.visual.props)) props.visual.props = [];

function addProp() {
    props.visual.props.push({ model: "", bone: 60309, pos: { x: 0, y: 0, z: 0 }, rot: { x: 0, y: 0, z: 0 } });
}
</script>
