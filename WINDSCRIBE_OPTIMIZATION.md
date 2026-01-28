# Windscribe Optimization for Double VPN

To achieve the best performance and stability with your Double VPN Browser Isolation system, adjust these settings in your Windscribe Windows client.

## 🚀 Recommended Connection Settings

| Setting | Recommended Value | Why? |
| :--- | :--- | :--- |
| **Protocol** | **WireGuard** | Much more efficient for nested tunnels. Lower latency. |
| **Port** | 443 (TCP) or 1194 (UDP) | Best for bypassing restrictions and compatibility. |
| **MTU** | Auto or 1420 | Ensures enough headroom for the inner tunnel (WARP). |
| **Firewall Mode** | Automatic | Acts as a kill switch to prevent leaks if the host VPN drops. |

## 🛠️ Step-by-Step Optimization

1.  **Switch to WireGuard**:
    *   Open Windscribe -> Preferences -> Connection.
    *   Change "Connection Mode" to **Manual**.
    *   Set "Protocol" to **WireGuard**.
2.  **Adjust Port**:
    *   Try Port **443** first. It is less likely to be throttled by ISPs when carrying nested traffic.
3.  **Check Firewall**:
    *   Ensure the "Firewall" toggle is **ON**. This ensures that if Windscribe disconnects, your WSL2/Docker traffic won't leak directly to your ISP.
4.  **DNS Considerations**:
    *   Windscribe's R.O.B.E.R.T. provides great protection, but if you experience resolve errors, try disabling "Unlock Streaming" or other aggressive filters in the Windscribe web portal.

## 📊 Performance expectation
With these settings, your latency should stay within **+30-50ms** of your base connection, even with both VPN layers active.
