<template>
    <span class="avatar" :style="{ background: unnamed ? '#3c4043' : contactColour(id) }">
        <UserRound v-if="unnamed" class="contact-avatar-icon" />
        <template v-else>{{ name.charAt(0).toUpperCase() }}</template>
    </span>
</template>

<script setup lang="ts">
import { computed } from "vue";
import { UserRound } from "@lucide/vue";
import { contactColour, isNumberName } from "@/stores/phone";

const props = defineProps<{ id: string; name: string }>();

const unnamed = computed(() => isNumberName(props.name));
</script>

<style scoped>
.contact-avatar-icon {
    width: 55%;
    height: 55%;
}
</style>
