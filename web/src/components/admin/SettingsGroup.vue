<template>
    <div class="flex flex-col gap-3 border-t border-border pt-4 first:border-t-0 first:pt-0">
        <div>
            <p class="flex items-center gap-1.5 text-[11px] font-semibold tracking-wide text-text-muted uppercase">
                <component :is="icon" v-if="icon" class="size-3.5" /> {{ title }}
            </p>
            <p v-if="hint" class="mt-0.5 text-[10px] text-text-faint">{{ hint }}</p>
        </div>
        <slot />
    </div>
</template>

<script setup lang="ts">
import type { Component } from "vue";

defineProps<{
    title: string;
    icon?: Component;
    hint?: string;
}>();
</script>
