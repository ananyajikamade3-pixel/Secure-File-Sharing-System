# 🔐 VaultDrop — Secure File Sharing System (Supabase Edition)

> **Zero-knowledge, end-to-end encrypted file sharing.**
> The server stores only ciphertext. Your files are encrypted in the browser before upload — the server never sees plaintext content, ever.

---

## 📁 Project Structure

```
VaultDrop/
├── frontend/                   # Static HTML/CSS/JS (Serverless)
│   ├── index.html              # Dashboard (Upload/Manage)
│   ├── download.html           # Dedicated Download + Decrypt page
│   ├── login.html              # Supabase Auth Login
│   ├── register.html           # Supabase Auth Registration
│   ├── css/                    # Glassmorphic UI styles
│   └── js/
│       ├── crypto.js           # AES-256-GCM encryption (Web Crypto API)
│       ├── api.js              # Supabase DB & Storage wrapper
│       ├── auth.js             # Supabase Auth session manager
│       ├── dashboard.js        # Dashboard UI logic
│       ├── download.js         # Decryption logic for download.html
│       └── supabase-config.js  # Supabase client initialization
│
├── supabase_schema.sql         # Consolidated DB schema (Tables, RLS, Triggers)
├── .env.example                # Template for environment variables
└── README.md                   # You are here
```

---

## ⚡ Setup & Deployment

### 1. Supabase Backend
1.  **Create Project**: Start a new project on [Supabase](https://supabase.com).
2.  **Run Schema**: Go to the **SQL Editor** and run the contents of `supabase_schema.sql`. This sets up the tables (`users`, `files`), RLS policies, and the user sync trigger.
3.  **Storage Bucket**: Go to **Storage** and create a **Private** bucket named `uploads`.
4.  **Get Keys**: Go to **Project Settings > API** and copy your `Project URL` and `anon public key`.

### 2. Frontend Configuration
1.  Open `frontend/js/supabase-config.js`.
2.  Paste your `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

### 3. Local Hosting
Serve the `frontend/` directory with any static server:
```bash
cd frontend
python -m http.server 3000
# Open http://localhost:3000
```

---

## 🔐 How Encryption Works

### 📤 Upload Flow
1. **User selects file** in the browser.
2. **Web Crypto API** generates:
   - Random **AES-256-GCM** key.
   - Random **IV/nonce** (96-bit).
3. **Encryption**: `encrypt(plaintext, key, IV)` → **Ciphertext**.
4. **Integrity**: `SHA-256(ciphertext)` → **Integrity Hash**.
5. **Metadata Storage**: The ciphertext is uploaded to Supabase Storage; the IV, Hash, and File Metadata are stored in Supabase Postgres.
6. **Key Delivery**: The key is displayed to the user. It is **never** sent to the server.

### 📥 Download Flow
1. **URL**: Recipient opens a link like `/download.html?file=<id>#key=<base64key>`.
2. **Fragment**: The `#key` is in the URL fragment, which browsers **never** send to the server.
3. **Verification**: The ciphertext is downloaded and verified against the stored **SHA-256 hash**.
4. **Decryption**: The Web Crypto API decrypts the file locally using the key from the URL.

---

## 🔒 Security Features
| Feature | Implementation |
|---------|----------------|
| **Algorithm** | AES-256-GCM (Authenticated Encryption) |
| **Architecture** | Zero-Knowledge (Client-side encryption) |
| **Auth** | Supabase GoTrue (JWT-based) |
| **Integrity** | SHA-256 verified before decryption |
| **Isolation** | Row Level Security (RLS) ensures users only see their own files |

---

## 📜 License
MIT — use freely.
