import { defineStore } from "pinia";
import { ref } from "vue";
import { fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { useAppStore } from "@/stores/app";

export type TestKind = "alcohol" | "drug";

export interface TestPerform {
    kind: TestKind;
    tester: string;
    seconds: number;
    holdSeconds: number;
}

export interface TestResult {
    kind: TestKind;
    name: string;
    promille?: number;
    positive?: boolean;
}

const RESULT_SECONDS = 8;

export const useTestsStore = defineStore("tests", () => {
    const preview = !isNative ? new URLSearchParams(window.location.search).get("view") : null;

    const perform = ref<TestPerform | null>(
        preview === "test-blow" ? { kind: "alcohol", tester: "Officer Davis", seconds: 20, holdSeconds: 4 }
            : preview === "test-swab" ? { kind: "drug", tester: "Officer Davis", seconds: 20, holdSeconds: 3 }
                : null,
    );
    const submitted = ref(false);
    const result = ref<TestResult | null>(null);

    let hideTimer: ReturnType<typeof setTimeout> | undefined;

    function closePerform() {
        perform.value = null;
        submitted.value = false;
        const app = useAppStore();
        if (app.view === "test") app.view = "none";
    }

    onNuiMessage("test:perform", (payload) => {
        perform.value = payload as TestPerform;
        submitted.value = false;
        result.value = null;
        useAppStore().open("test");
    });

    onNuiMessage("test:perform-close", closePerform);

    onNuiMessage("test:show", (payload) => {
        result.value = payload as TestResult;
        clearTimeout(hideTimer);

        hideTimer = setTimeout(() => {
            result.value = null;
            closePerform();
        }, RESULT_SECONDS * 1000);
    });

    function done() {
        submitted.value = true;
        fetchNui("test:answer", { outcome: "done" });

        if (!isNative && perform.value) {
            const kind = perform.value.kind;
            setTimeout(() => {
                result.value = kind === "alcohol" ? { kind, name: "You", promille: 0.62 } : { kind, name: "You", positive: false };
            }, 800);
        }
    }

    function refuse() {
        fetchNui("test:answer", { outcome: "refused" });
        closePerform();
    }

    return { perform, submitted, result, done, refuse };
});
