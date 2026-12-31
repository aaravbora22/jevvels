
# Jevvels

### Your jewelry. Your portfolio. All in one place.

**Jevvels** is a mobile application built to simplify how people manage, track, and value their jewelry and precious metal assets. From organizing jewelry collections and purchase records to monitoring live metal prices, Jevvels brings everything together in one secure, intuitive platform.

**Website:** [jevvels.com](https://jevvels.com)

**Platform:** iOS | Available on the Apple App Store

---

## App Screenshots
<img width="129" height="279" alt="Jevvels_Settings" src="https://github.com/user-attachments/assets/608e7d24-0b25-445d-8b2c-77bb63b867d6" />
<img width="129" height="279" alt="image" src="https://github.com/user-attachments/assets/e70c7720-ade0-4ae3-8139-978fdb074832" />
<img width="129" height="279" alt="image" src="https://github.com/user-attachments/assets/7b11c896-8e1d-44d5-9387-8333c2e3b8d9" />
<img width="129" height="279" alt="image" src="https://github.com/user-attachments/assets/f1ed0ad1-6a71-45f9-a318-696fd5ff6cf1" />
<img width="129" height="279" alt="image" src="https://github.com/user-attachments/assets/3c6ad2e3-ee19-4797-8e84-914402824c2d" />







---

## Features

### Jewelry Portfolio Management
- Digitally organize and manage jewelry and precious metal assets.
- Store item details, purchase information, invoices, and images.
- Keep track of an entire collection from a single dashboard.

### Live Metal Prices & Valuation
- Integrates live precious metal pricing through REST APIs.
- Tracks changes in asset valuations based on current market prices.
- Provides interactive charts for visualizing metal price movements.

### Portfolio Analytics
- View consolidated portfolio valuations.
- Monitor individual asset values and overall portfolio performance.
- Understand the value of physical assets through an intuitive dashboard.

### Secure Cloud Storage & Synchronization
- Cloud-backed data management powered by Supabase.
- Offline-capable data synchronization using PowerSync.
- Biometric authentication with Face ID / Touch ID for secure access.

---

## Tech Stack

| Technology | Usage |
|---|---|
| **Flutter / Dart** | Cross-platform mobile application development |
| **Supabase** | Backend infrastructure, authentication, and database |
| **PowerSync** | Offline-first data synchronization |
| **TypeScript** | Backend business logic |
| **Supabase Edge Functions** | Serverless API integrations and data processing |
| **REST APIs** | Live precious metal price integration |
| **TradingView / HTML Widgets** | Interactive market price visualization |

---

## Architecture

Jevvels follows a cloud-backed, offline-capable mobile architecture.

```text
                ┌──────────────────────┐
                │    Flutter Mobile    │
                │     Application      │
                └──────────┬───────────┘
                           │
            ┌──────────────┴──────────────┐
            │                             │
     ┌──────▼──────┐              ┌───────▼────────┐
     │  PowerSync  │              │    Supabase    │
     │ Offline Sync│◄────────────►│    Backend     │
     └─────────────┘              └───────┬────────┘
                                         │
                              ┌──────────▼──────────┐
                              │ Supabase Edge       │
                              │ Functions           │
                              │ (TypeScript)        │
                              └──────────┬──────────┘
                                         │
                              ┌──────────▼──────────┐
                              │ External Metal      │
                              │ Pricing REST APIs   │
                              └─────────────────────┘
```

The application combines Flutter's responsive UI framework with Supabase's cloud infrastructure and PowerSync's local-first synchronization to provide a smooth experience across network conditions.

---

## Project Structure

```text
lib/
├── main.dart          Starts the app
├── core/              Shared by every feature
│   ├── config/        Which server each version of the app uses
│   ├── database/      Data on the phone, and syncing it
│   └── ui/            Colors, text, buttons, cards and fields
└── features/          One folder per part of the app
    ├── app_lock/      Face ID and Touch ID
    ├── auth/          Login, sign up and password reset
    ├── dashboard/     Home screen
    ├── entries/       Items and bills: adding, listing, photos
    ├── metals/        Metal prices and values
    └── settings/
test/                  Same folders as lib/
supabase/              Server database setup and changes
powersync/             Rules for what syncs to each phone
```

Inside a feature, `data/` loads and saves, `pages/` are full screens and
`widgets/` are parts of a screen. `core/` never uses anything from `features/`.

---

## Engineering Highlights

- **End-to-end development:** Designed, developed, and published a production iOS application.
- **Serverless backend:** Implemented TypeScript-based Supabase Edge Functions for backend operations and external API communication.
- **Offline-first architecture:** Integrated PowerSync to support local data access and synchronization with Supabase.
- **Real-time market integration:** Connected external pricing services to dynamically calculate jewelry and precious metal valuations.
- **Interactive financial visualization:** Embedded TradingView charts using HTML widgets within Flutter.
- **Secure user experience:** Implemented cloud-backed authentication and biometric app access.

---

## Website

Explore Jevvels at **[jevvels.com](https://jevvels.com)**.

---

## Developer

**Aarav Bora**

Computer Science @ Purdue University

Built Jevvels independently, from initial product design and backend architecture to development and App Store deployment.

---

*Built to make managing physical assets as intuitive as managing a digital portfolio.*
