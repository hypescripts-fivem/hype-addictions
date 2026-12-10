<template>
    <span class="ticks" :class="status" :title="titles[status]">
        <Clock3 v-if="status === 'pending'" class="size-2.5" />
        <Check v-else-if="status === 'sent'" class="size-3" />
        <CheckCheck v-else class="size-3" />
    </span>
</template>

<script setup lang="ts">
import { Check, CheckCheck, Clock3 } from "@lucide/vue";

defineProps<{ status: "pending" | "sent" | "delivered" | "read" }>();

const titles = { pending: "Sending", sent: "Sent", delivered: "Delivered", read: "Read" };
</script>

<style scoped>
.ticks {
    display: inline-flex;
    vertical-align: -2px;
    margin-left: 4px;
    color: rgba(255, 255, 255, 0.6);
}

.ticks.read {
    color: #53bdeb;
}
</style>
