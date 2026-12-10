<template>
    <label class="flex min-w-0 flex-col gap-1">
        <span v-if="label" class="truncate text-[11px] font-medium text-text-muted">{{ label }}</span>
        <Inputs size="sm" :placeholder="placeholder" :model-value="model ?? ''" @update:model-value="model = String($event ?? '')" />
        <span v-if="hint" class="text-[10px] leading-snug text-text-faint">{{ hint }}</span>
    </label>
</template>

<script setup lang="ts">
import { Inputs } from "@vezironi/veyra-ui";

defineProps<{ label?: string; hint?: string; placeholder?: string }>();

const model = defineModel<string | undefined>({ required: true });
</script>
