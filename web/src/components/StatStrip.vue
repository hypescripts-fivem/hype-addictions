<template>
    <dl class="grid shrink-0 gap-px overflow-hidden rounded-xl border border-border bg-border" :style="{ gridTemplateColumns: `repeat(${stats.length}, minmax(0, 1fr))` }">
        <div v-for="stat in stats" :key="stat.label" class="flex min-w-0 flex-col gap-2 bg-bg-surface px-4 py-3">
            <dt class="truncate text-xs text-text-muted">{{ stat.label }}</dt>
            <dd class="flex whitespace-nowrap text-2xl leading-none font-medium tabular-nums text-text-primary" :style="{ color: stat.color }">
                <AnimatedNumber :value="stat.value" />
            </dd>
        </div>
    </dl>
</template>

<script setup lang="ts">
import { AnimatedNumber } from "@vezironi/veyra-ui";

export interface Stat {
    label: string;
    value: string | number;
    // Only for a value that needs attention, plain numbers stay neutral
    color?: string;
}

defineProps<{ stats: Stat[] }>();
</script>
