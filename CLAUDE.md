# Suivi-client — carte du projet (à lire en premier)

Plateforme de suivi de projet client (PRISMAE / Jérémie & Jeannette, production
vidéo & photo, La Réunion). Site statique + Supabase, déployé sur Vercel
(`suivi-client.vercel.app`). Langue : **français**.

> But de ce fichier : éviter de relire tout le code à chaque session. Il dit où
> se trouve chaque chose et quel fichier toucher pour telle modification.

## Où travailler
- **Copie de travail : ce dépôt** (`~/Documents/Suivi-client`), branche `main`.
- ⚠️ Ne PAS utiliser `~/Documents/GitHub/Suivi client` : c'est un ancien clone mort,
  déconnecté de l'histoire réelle.
- Après édition d'un fichier `public/*.html` : `cd files/suivi-projet && npm run build:css`
  (recompile `styles.css` + `styles-studio.css`) puis commit + push (`main`).

## Arborescence utile
```
files/suivi-projet/
├─ CLAUDE.md              ← contexte détaillé (modèle de données, charte, état)
├─ schema.sql             ← schéma complet (fresh install)
├─ supabase/
│  ├─ NOTIFICATIONS.md                     ← mise en place emails (Brevo) + §6 domaine
│  ├─ migration-*.sql                      ← migrations (toutes appliquées en live)
│  └─ functions/notify/index.ts            ← Edge Function email (Brevo)
├─ tailwind.config.cjs / tailwind.studio.config.cjs
└─ public/                ← racine servie par Vercel
   ├─ index.html          ← page d'accueil
   ├─ suivi.html          ← page CLIENT bleue (PRISMAE)
   ├─ suivi-studio.html   ← page CLIENT or (Studio)
   ├─ suivi-mariage.html  ← page CLIENT ivoire/or (Mariage)
   ├─ admin.html          ← console admin (auth, CRUD, QR, export, historique)
   ├─ sw.js               ← service worker PWA (bump VERSION si assets changent)
   └─ styles.css / styles-studio.css / fonts.css / fonts/ / icônes / manifest
```

## Pour modifier X → toucher Y
| Modification | Fichier(s) |
|---|---|
| Page client (bleu) : contenu/porte email/logique | `public/suivi.html` |
| Page client (or) : idem style Studio | `public/suivi-studio.html` |
| Page client (ivoire/or) : style Mariage | `public/suivi-mariage.html` (+ `fonts-mariage.css`, `tailwind.mariage.config.cjs`) |
| Console admin : liste, fiche, création, historique | `public/admin.html` |
| BDD (tables, RLS, RPC, triggers) | `schema.sql` (+ écrire une migration dans `supabase/`) |
| Emails (contenu, expéditeur, avis Google) | `supabase/functions/notify/index.ts` + `NOTIFICATIONS.md` |
| PWA / cache / offline | `public/sw.js` (+ enregistrement en bas des pages) |
| Couleurs / polices Tailwind | `tailwind*.config.cjs` puis `npm run build:css` |

## Faits établis (ne pas re-déduire)
- **Supabase** : `https://omqskfgodwycorwokwzo.supabase.co`. Clé publishable en dur
  dans les pages (publique, OK). Ne jamais mettre la clé `secret`.
- **Token client** : hex (URL-safe), généré par défaut en base. Lien : `suivi.html?p=TOKEN`.
- **Sécurité BDD** : RLS via `is_admin()` (email admin). Le client passe par des RPC
  `security definer` (`get_project_by_token`, `set_client_email`, `register_project_view`).
- **Porte email client** : email obligatoire pour voir le suivi. Clés `localStorage` :
  - `suivi_email_<token>` : email déjà saisi sur cet appareil (ne pas redemander).
  - `sc_admin_until` : posé par `admin.html` (activité admin, 30 min) → fait sauter la
    porte pour l'admin sur les liens client.
  - `sc_no_track` = `"1"` : posé par le bouton « Ne pas compter cet appareil » de
    `admin.html` (permanent, par navigateur) → les pages client n'enregistrent ni
    consultation ni clic de livraison depuis cet appareil.
- **supabase-js est paresseux** : `sb.rpc(...)` / `sb.from(...)` n'envoient la requête
  qu'au moment où on la consomme. Un appel « fire-and-forget » sans `await` ni
  `.then()` ne part **jamais**, en silence. C'est ce qui a fait que les vues n'ont
  rien enregistré de juin à septembre 2026.
- **Admin** : session en `sessionStorage` (déconnexion à la fermeture) + auto-logout
  30 min d'inactivité. Login Supabase Auth (email/mot de passe).
- **Trois styles** commutés par projet (`style` = `prismae` | `studio` | `mariage`) :
  `suivi.html` est la porte d'entrée et redirige vers `suivi-studio.html` si `style = studio`,
  vers `suivi-mariage.html` si `style = mariage`. Le style Mariage reprend la charte du
  site de mariage (fond ivoire, or, polices Pretty Dahlia / Copperplate Gothic / LEMON MILK).

## Migrations
Aucune migration en attente (vérifié le 2026-09-21 sur la base live) :
- `supabase/migration-securite-historique.sql` (RLS durcie + `step_history`) : appliquée.
- `supabase/migration-clics-livraison.sql` (compteur + journal des ouvertures du lien de
  livraison : `delivery_click_count`, table `delivery_clicks`, RPC
  `register_delivery_click`) : appliquée.

Pour une nouvelle migration : l'écrire dans `supabase/`, rejouable, et écrire le front
pour qu'il tienne avant son application. Voir aussi `files/suivi-projet/CLAUDE.md`.
