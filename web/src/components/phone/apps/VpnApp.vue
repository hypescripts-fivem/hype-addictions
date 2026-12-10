<template>
    <div class="flex flex-1 flex-col items-center gap-3 px-4 pt-6 text-center">
        <button
            type="button"
            :class="['power', { on: phone.vpn }]"
            :disabled="busy || !paid"
            :aria-label="phone.vpn ? 'Disconnect' : 'Connect'"
            @click="toggle"
        >
            <ShieldCheck v-if="phone.vpn" class="size-9" />
            <ShieldOff v-else class="size-9" />
        </button>

        <div>
            <p class="text-[14px] font-semibold">{{ phone.vpn ? "Connected" : paid ? "Not connected" : "No subscription" }}</p>
            <p class="mt-1 text-[10px] leading-snug opacity-70">
                {{ phone.vpn ? "Your messages are encrypted and routed through a private server." : "Your messages can be traced. Connect before texting anyone." }}
            </p>
        </div>

        <p v-if="error" class="w-full rounded-lg bg-[#f28b82]/15 px-2 py-1 text-[10px] text-[#f28b82]">{{ error }}</p>

        <div class="w-full rounded-xl bg-white/5 px-3 py-2 text-left text-[10px]">
            <div class="flex items-center justify-between">
                <span class="opacity-60">Plan</span>
                <span class="flex items-center gap-1"><Clock class="size-3" /> {{ paid ? `${left} left` : "Expired" }}</span>
            </div>
            <button type="button" class="buy" :disabled="busy" @click="buy">
                {{ paid ? "Extend" : "Subscribe" }} · ${{ phone.vpnPlan.price.toLocaleString() }} / {{ phone.vpnPlan.hours }}h
            </button>
        </div>

        <div class="w-full rounded-xl bg-white/5 px-3 py-2 text-left text-[10px]">
            <div class="flex items-center justify-between">
                <span class="opacity-60">Server</span>
                <span class="flex items-center gap-1"><Globe class="size-3" /> {{ phone.vpn ? "Liberty City #4" : "—" }}</span>
            </div>
            <div class="mt-1 flex items-center justify-between">
                <span class="opacity-60">Protocol</span>
                <span>{{ phone.vpn ? "WireGuard" : "—" }}</span>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, ref } from "vue";
import { Clock, Globe, ShieldCheck, ShieldOff } from "@lucide/vue";
import { usePhoneStore } from "@/stores/phone";

const phone = usePhoneStore();
const busy = ref(false);
const error = ref<string | null>(null);

const openedAt = ref(Date.now());
const tick = ref(Date.now());
const timer = setInterval(() => { tick.value = Date.now(); }, 30000);
onBeforeUnmount(() => clearInterval(timer));

const seconds = computed(() => Math.max(0, phone.vpnPlan.seconds - Math.floor((tick.value - openedAt.value) / 1000)));
const paid = computed(() => seconds.value > 0);
const left = computed(() => {
    const total = seconds.value;
    const hours = Math.floor(total / 3600);
    const minutes = Math.floor((total % 3600) / 60);
    return hours > 0 ? `${hours}h ${minutes}m` : `${Math.max(1, minutes)}m`;
});

function restartClock() {
    openedAt.value = Date.now();
    tick.value = Date.now();
}

async function toggle() {
    busy.value = true;
    error.value = await phone.setVpn(!phone.vpn);
    restartClock();
    busy.value = false;
}

async function buy() {
    busy.value = true;
    error.value = await phone.buyVpn();
    restartClock();
    busy.value = false;
}
</script>

<style scoped>
.power {
    width: 92px;
    height: 92px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    background: #2d2f33;
    color: rgba(255, 255, 255, 0.6);
    box-shadow: inset 0 0 0 3px rgba(255, 255, 255, 0.08);
    transition: background 0.25s, color 0.25s, box-shadow 0.25s;
}

.power:disabled {
    opacity: 0.5;
    cursor: default;
}

.buy {
    width: 100%;
    height: 26px;
    margin-top: 6px;
    border-radius: 999px;
    background: #0f9d58;
    font-size: 11px;
    font-weight: 700;
}

.buy:disabled {
    opacity: 0.5;
}

.power.on {
    background: #0f9d58;
    color: #fff;
    box-shadow: 0 0 0 6px rgba(15, 157, 88, 0.25);
}
</style>
