<template>
    <Badge :variant="variant" :color="color" :dot="dot" class="rounded-md border-0 px-1.5">
        <slot />
    </Badge>
</template>

<script setup lang="ts">
import { Badge } from "@vezironi/veyra-ui";

withDefaults(defineProps<{
    variant?: "default" | "outline" | "success" | "muted" | "danger";
    color?: string;
    dot?: boolean;
}>(), { variant: "muted", color: undefined });
</script>
