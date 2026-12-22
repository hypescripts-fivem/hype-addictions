<template>
    <DialogPanel :name="npc.name" :text="npc.busy && sentOffer ? '…' : npc.text" :error="npc.error">
        <template v-if="!npc.done" #default>
            <form v-if="npc.offer" class="flex items-center gap-2" @submit.prevent="sendOffer">
                <div class="w-40">
                    <Inputs v-model="amount" type="number" size="sm" :min="1" :placeholder="String(npc.offer.total)" :aria-label="npc.labels.send" />
                </div>
                <Button type="submit" variant="solid" size="sm" :disabled="npc.busy || !valid">{{ npc.labels.send }}</Button>
                <Button variant="secondary" size="sm" :disabled="npc.busy" @click="npc.cancelOffer()">{{ npc.labels.back }}</Button>
            </form>

            <div v-else class="flex flex-wrap gap-2">
                <Button v-for="option in npc.options" :key="option.id" size="sm" :disabled="npc.busy" @click="npc.choose(option.id)">
                    {{ option.label }}
                </Button>
            </div>
        </template>
    </DialogPanel>
</template>

<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { Button, Inputs } from "@vezironi/veyra-ui";
import DialogPanel from "@/components/DialogPanel.vue";
import { useNpcStore } from "@/stores/npc";

const npc = useNpcStore();
const amount = ref<string | number | undefined>();
const sentOffer = ref(false);

const valid = computed(() => {
    const value = Number(amount.value);
    return Number.isInteger(value) && value > 0;
});

watch(() => npc.offer, (offer) => {
    if (offer) amount.value = undefined;
});

async function sendOffer() {
    if (!valid.value) return;
    sentOffer.value = true;
    await npc.choose("offer", Number(amount.value));
    sentOffer.value = false;
}
</script>
