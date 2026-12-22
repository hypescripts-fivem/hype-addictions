<template>
    <div class="flex min-w-0 flex-col gap-1.5">
        <SelectField :model-value="choice" :options="menu" :label="label" :hint="custom ? undefined : hint" @update:model-value="pick" />
        <TextField v-if="custom" v-model="model" :placeholder="placeholder ?? 'Name'" :hint="hint" />
    </div>
</template>

<script setup lang="ts">
import { computed, ref, watch } from "vue";
import SelectField from "@/components/admin/SelectField.vue";
import TextField from "@/components/admin/TextField.vue";

const props = withDefaults(defineProps<{
    options: { label: string; value: string }[];
    label: string;
    hint?: string;
    placeholder?: string;
    allowNone?: boolean;
}>(), { allowNone: true, hint: undefined, placeholder: undefined });

const model = defineModel<string>({ required: true });

const NONE = "__none__";
const CUSTOM = "__custom__";

const isPreset = (value: string) => props.options.some((option) => option.value === value);

const custom = ref(!!model.value && !isPreset(model.value));

watch(model, (value) => {
    if (value && !isPreset(value)) custom.value = true;
    else if (value && isPreset(value)) custom.value = false;
});

const menu = computed(() => [
    ...(props.allowNone ? [{ label: "None", value: NONE }] : []),
    ...props.options,
    { label: "Custom…", value: CUSTOM },
]);

const choice = computed(() => {
    if (custom.value) return CUSTOM;
    if (!model.value) return props.allowNone ? NONE : undefined;
    return model.value;
});

function pick(value: string | undefined) {
    if (value === CUSTOM) {
        custom.value = true;
        return;
    }
    custom.value = false;
    model.value = !value || value === NONE ? "" : value;
}
</script>
