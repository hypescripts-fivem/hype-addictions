<template>
    <section class="flex min-h-0 flex-col overflow-hidden rounded-xl border border-border bg-bg-surface">
        <header class="flex shrink-0 items-center justify-between gap-3 border-b border-border px-4 py-3">
            <h3 class="flex items-baseline gap-2 text-sm font-medium text-text-primary">
                {{ title }}
                <span v-if="count !== undefined" class="text-xs font-normal tabular-nums text-text-faint">{{ count }}</span>
            </h3>
            <slot name="actions" />
        </header>
        <slot />
    </section>
</template>

<script setup lang="ts">
defineProps<{
    title: string;
    count?: number;
}>();
</script>
