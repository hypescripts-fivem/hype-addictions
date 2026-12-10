<template>
    <div class="reset-backdrop" @click.self="!busy && emit('cancel')">
        <div class="reset-sheet">
            <span class="reset-icon"><RotateCcw class="size-4" /></span>
            <p class="text-[13px] font-semibold">Reset this phone?</p>
            <p class="balanced text-center text-[10px] leading-snug opacity-70">
                This erases contacts, messages, profile and HSChat on this phone. The SIM card stays.
            </p>
            <p v-if="error" class="w-full truncate text-center text-[10px] text-[#f28b82]">{{ error }}</p>
            <div class="mt-1 grid w-full grid-cols-2 gap-2">
                <button type="button" class="sheet-btn" :disabled="busy" @click="emit('cancel')">Cancel</button>
                <button type="button" class="sheet-btn danger" :disabled="busy" @click="reset">{{ busy ? "Resetting…" : "Reset" }}</button>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import { ref } from "vue";
import { RotateCcw } from "@lucide/vue";
import { usePhoneStore } from "@/stores/phone";

const emit = defineEmits<{ cancel: [] }>();
const phone = usePhoneStore();
const busy = ref(false);
const error = ref("");

async function reset() {
    if (busy.value) return;
    busy.value = true;
    error.value = "";
    error.value = (await phone.resetPhone()) ?? "";
    busy.value = false;
}
</script>

<style scoped>
.reset-backdrop {
    position: absolute;
    left: 0;
    right: 0;
    top: 18px;
    bottom: 0;
    z-index: 55;
    display: flex;
    flex-direction: column;
    justify-content: flex-end;
    background: rgba(0, 0, 0, 0.55);
    animation: fade-in 0.18s ease-out;
}

.reset-sheet {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 6px;
    margin: 0 6px 6px;
    padding: 14px 12px 12px;
    border-radius: 18px;
    background: #202124;
    box-shadow: 0 -6px 20px rgba(0, 0, 0, 0.4);
    animation: slide-up 0.24s cubic-bezier(0.2, 0.9, 0.3, 1);
}

.reset-icon {
    width: 34px;
    height: 34px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: rgba(242, 139, 130, 0.14);
    color: #f28b82;
}

.sheet-btn {
    height: 30px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.08);
    font-size: 11px;
    font-weight: 600;
    white-space: nowrap;
    cursor: pointer;
}

.sheet-btn:hover:not(:disabled) {
    background: rgba(255, 255, 255, 0.14);
}

.sheet-btn.danger {
    background: rgba(242, 139, 130, 0.16);
    color: #f28b82;
}

.sheet-btn.danger:hover:not(:disabled) {
    background: rgba(242, 139, 130, 0.26);
}

.sheet-btn:disabled {
    opacity: 0.5;
    cursor: default;
}

.balanced {
    text-wrap: balance;
}

@keyframes fade-in {
    from { opacity: 0; }
}

@keyframes slide-up {
    from { transform: translateY(100%); }
}
</style>
