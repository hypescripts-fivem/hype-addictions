<template>
    <div class="flex flex-col gap-3 border-t border-border pt-4 first:border-t-0 first:pt-0">
        <div class="flex flex-col gap-1">
            <p class="text-xs font-medium text-text-primary">{{ title }}</p>
            <p v-if="hint" class="max-w-prose text-xs text-text-faint">{{ hint }}</p>
        </div>
        <slot />
    </div>
</template>

<script setup lang="ts">
defineProps<{
    title: string;
    hint?: string;
}>();
</script>
