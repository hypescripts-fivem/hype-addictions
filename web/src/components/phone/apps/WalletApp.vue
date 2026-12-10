<template>
    <div class="flex flex-1 flex-col gap-2 p-3">
        <div class="total">
            <p class="text-[10px] uppercase tracking-wider opacity-70">Total</p>
            <p class="text-[24px] font-semibold leading-tight">${{ format(total) }}</p>
        </div>

        <p v-if="!phone.wallet.length" class="py-4 text-center text-[11px] opacity-60">Loading…</p>

        <div v-for="account in phone.wallet" :key="account.id" class="row">
            <span class="badge" :style="{ background: meta(account.id).colour }">
                <component :is="meta(account.id).icon" class="size-4" />
            </span>
            <span class="flex-1 text-[12px] font-medium">{{ meta(account.id).label }}</span>
            <span class="text-[12px] font-semibold tabular-nums">${{ format(account.amount) }}</span>
        </div>

        <button type="button" class="refresh" @click="phone.loadWallet()">
            <RefreshCw class="size-3" /> Refresh
        </button>
    </div>
</template>

<script setup lang="ts">
import { computed, onMounted, type Component } from "vue";
import { Banknote, Landmark, RefreshCw, Skull } from "@lucide/vue";
import { usePhoneStore } from "@/stores/phone";

const phone = usePhoneStore();

const total = computed(() => phone.wallet.reduce((sum, account) => sum + account.amount, 0));
const format = (value: number) => value.toLocaleString("en-US");

function meta(id: string): { label: string; icon: Component; colour: string } {
    if (id === "cash") return { label: "Cash", icon: Banknote, colour: "#188038" };
    if (id === "bank") return { label: "Bank", icon: Landmark, colour: "#1a73e8" };
    return { label: id === "black_money" ? "Dirty money" : id.replace(/_/g, " "), icon: Skull, colour: "#5f6368" };
}

onMounted(() => phone.loadWallet());
</script>

<style scoped>
.total {
    padding: 12px;
    border-radius: 14px;
    background: linear-gradient(135deg, #f9ab00, #e37400);
    color: #1f1300;
}

.row {
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 8px 10px;
    border-radius: 12px;
    background: rgba(255, 255, 255, 0.05);
}

.badge {
    width: 28px;
    height: 28px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
}

.refresh {
    margin-top: auto;
    align-self: center;
    display: flex;
    align-items: center;
    gap: 4px;
    padding: 4px 10px;
    border-radius: 999px;
    font-size: 10px;
    opacity: 0.7;
}
</style>
