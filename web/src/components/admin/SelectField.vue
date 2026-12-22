<template>
    <!-- Same order as NumberField and TextField, veyra-ui's own hint sits above the field -->
    <div role="group" :aria-label="label" class="flex min-w-0 flex-col gap-1.5">
        <span v-if="label" class="truncate text-xs font-medium text-text-muted">{{ label }}</span>
        <SelectMenu v-model="model" :options="options" size="sm" />
        <span v-if="hint" class="text-xs text-text-faint">{{ hint }}</span>
    </div>
</template>

<script setup lang="ts">
import { SelectMenu } from "@vezironi/veyra-ui";

defineProps<{ options: { label: string; value: string }[]; label?: string; hint?: string }>();

const model = defineModel<string>();
</script>
