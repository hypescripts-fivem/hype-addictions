<template>
    <div class="lock">
        <div class="mt-4 flex flex-col items-center text-center">
            <Lock class="size-3 opacity-70" />
            <p class="mt-1.5 text-[38px] font-light leading-none tracking-tight">{{ clock }}</p>
            <p class="mt-1 w-full truncate px-4 text-[10px] opacity-80">{{ date }}</p>
            <p v-if="phone.profile.name" class="mt-2 flex max-w-full items-center justify-center gap-1.5 px-4 text-[10px] opacity-90">
                <span class="mini-avatar" :style="{ background: phone.profile.color ?? '#5f6368' }">{{ phone.profile.name.charAt(0).toUpperCase() }}</span>
                <span class="truncate">{{ phone.profile.name }}</span>
            </p>
        </div>

        <div class="mt-auto flex flex-col items-center pb-2">
            <p class="status" :class="{ error: !!message && !lockedOut, wait: lockedOut }">
                <template v-if="lockedOut"><Timer class="size-3 flex-none" /> Try again in {{ countdown }}</template>
                <template v-else>{{ message || "Enter PIN" }}</template>
            </p>
            <PinPad ref="pad" class="mt-2" :key-size="40" :disabled="lockedOut" :busy="busy" @complete="submit" />
            <button type="button" class="forgot" @click="confirmReset = true">Forgot PIN? <span class="font-semibold">Reset phone</span></button>
        </div>

        <ResetSheet v-if="confirmReset" @cancel="confirmReset = false" />
    </div>
</template>

<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { Lock, Timer } from "@lucide/vue";
import PinPad from "@/components/phone/PinPad.vue";
import ResetSheet from "@/components/phone/ResetSheet.vue";
import { usePhoneStore } from "@/stores/phone";

defineProps<{ clock: string; date: string }>();

const phone = usePhoneStore();
const pad = ref<InstanceType<typeof PinPad> | null>(null);
const busy = ref(false);
const message = ref("");
const confirmReset = ref(false);

const lockedOut = computed(() => phone.lockSeconds > 0);
const countdown = computed(() => `${Math.floor(phone.lockSeconds / 60)}:${String(phone.lockSeconds % 60).padStart(2, "0")}`);

watch(lockedOut, (out) => { if (!out) message.value = ""; });

async function submit(pin: string) {
    if (busy.value || lockedOut.value) return;
    busy.value = true;
    const result = await phone.unlock(pin);
    busy.value = false;
    if (result.unlocked) return;

    pad.value?.fail();
    if (result.error) message.value = result.error;
    else if (result.lockSeconds) message.value = "";
    else if (result.attemptsLeft !== undefined) {
        message.value = `Wrong PIN, ${result.attemptsLeft} ${result.attemptsLeft === 1 ? "attempt" : "attempts"} left`;
    } else message.value = "Wrong PIN";
}

function back() {
    if (!confirmReset.value) return false;
    confirmReset.value = false;
    return true;
}

defineExpose({ back });
</script>

<style scoped>
.lock {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    background: linear-gradient(180deg, rgba(0, 0, 0, 0.05) 0%, rgba(0, 0, 0, 0.35) 100%);
    text-shadow: 0 1px 3px rgba(0, 0, 0, 0.35);
}

.mini-avatar {
    width: 16px;
    height: 16px;
    flex: none;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 9px;
    font-weight: 700;
    text-shadow: none;
}

.status {
    flex: none;
    height: 16px;
    max-width: 100%;
    display: flex;
    align-items: center;
    gap: 4px;
    padding: 0 10px;
    overflow: hidden;
    font-size: 10px;
    white-space: nowrap;
    opacity: 0.85;
}

.status.error {
    color: #f6aea9;
    opacity: 1;
}

.status.wait {
    color: #fdd663;
    opacity: 1;
    font-variant-numeric: tabular-nums;
}

.forgot {
    margin-top: 8px;
    padding: 3px 8px;
    border-radius: 999px;
    font-size: 9px;
    white-space: nowrap;
    opacity: 0.75;
    cursor: pointer;
}

.forgot:hover {
    opacity: 1;
    background: rgba(255, 255, 255, 0.08);
}
</style>
