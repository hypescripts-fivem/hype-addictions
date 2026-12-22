export interface Wallpaper {
    id: string;
    name: string;
    css: string;
}

export const wallpapers: Wallpaper[] = [
    {
        id: "aurora",
        name: "Aurora",
        css: "linear-gradient(180deg, #33434a 0%, #14191c 100%)",
    },
    {
        id: "ember",
        name: "Ember",
        css: "linear-gradient(180deg, #57301f 0%, #1a1210 100%)",
    },
    {
        id: "ocean",
        name: "Ocean",
        css: "linear-gradient(180deg, #1f4658 0%, #0d171d 100%)",
    },
    {
        id: "forest",
        name: "Forest",
        css: "linear-gradient(180deg, #2c4632 0%, #111713 100%)",
    },
    {
        id: "mono",
        name: "Mono",
        css: "linear-gradient(180deg, #37383c 0%, #131315 100%)",
    },
    {
        id: "dusk",
        name: "Dusk",
        css: "linear-gradient(180deg, #252a33 0%, #7a5138 100%)",
    },
];

export const defaultWallpaper = "aurora";

export function toWallpaperId(id: unknown): string {
    return typeof id === "string" && wallpapers.some((entry) => entry.id === id) ? id : defaultWallpaper;
}

export function wallpaperCss(id: unknown): string {
    const found = wallpapers.find((entry) => entry.id === toWallpaperId(id));
    return (found ?? wallpapers[0]).css;
}
