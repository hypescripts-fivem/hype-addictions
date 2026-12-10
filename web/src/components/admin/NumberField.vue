<template>
    <label class="flex min-w-0 flex-col gap-1">
        <span v-if="label" class="truncate text-[11px] font-medium text-text-muted">{{ label }}</span>
        <Inputs
            type="number"
            size="sm"
            :min="min"
            :max="max"
            :step="step ?? 1"
            :model-value="model"
            @update:model-value="update"
        />
        <span v-if="hint" class="text-[10px] leading-snug text-text-faint">{{ hint }}</span>
    </label>
</template>

<script setup lang="ts">
import { Inputs } from "@vezironi/veyra-ui";

defineProps<{ label?: string; hint?: string; min?: number; max?: number; step?: number }>();

const model = defineModel<number | undefined>({ required: true });

function update(value: string | number | undefined) {
    const number = Number(value);
    if (value === "" || value === undefined || !Number.isFinite(number)) return;
    model.value = number;
}
</script>
