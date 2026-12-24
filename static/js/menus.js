document.addEventListener("DOMContentLoaded", () => {
    const toggle = document.querySelector(".site-nav__toggle");
    const nav = document.getElementById("site-nav");

    const setNav = (open) => {
        if (!toggle || !nav) return;
        toggle.setAttribute("aria-expanded", String(open));
        nav.toggleAttribute("data-open", open);
    };

    if (toggle && nav) {
        toggle.addEventListener("click", () => {
            setNav(toggle.getAttribute("aria-expanded") !== "true");
        });
    }

    // The row menus are plain <details>, so they open and close with no JS at
    // all. That matters: these rows are swapped in by htmx, and a listener
    // registered here would never reach a row that arrives later. Everything
    // below only adds the dismissal a native disclosure doesn't give, and it
    // is delegated on document so swapped-in rows are covered too.
    const closeMenus = (except) => {
        document.querySelectorAll(".profile-post__menu[open]").forEach((menu) => {
            if (menu !== except) menu.removeAttribute("open");
        });
    };

    document.addEventListener("click", (event) => {
        if (!(event.target instanceof Element)) return;
        // A tap on the scrim lands on the <details> itself rather than on the
        // trigger or the panel, so it counts as outside and dismisses.
        const inside =
            event.target.closest(".profile-post__menu-trigger") ||
            event.target.closest(".profile-post__menu-items");
        closeMenus(inside ? event.target.closest(".profile-post__menu") : null);
        if (!event.target.closest(".site-header__inner")) setNav(false);
    });

    document.addEventListener("keydown", (event) => {
        if (event.key !== "Escape") return;
        closeMenus(null);
        setNav(false);
    });
});
