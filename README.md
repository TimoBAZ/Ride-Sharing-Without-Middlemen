# 🚗 Ride-Sharing Without Middlemen

A decentralized ride-sharing smart contract built on Stacks that enables direct connections between riders and drivers with automatic fare escrow and release.

## 🌟 Features

- 🚘 **Direct P2P Connection**: Riders and drivers connect directly without intermediaries
- 💰 **Automatic Escrow**: Fares are escrowed in smart contract and auto-released upon completion
- ⭐ **Rating System**: Mutual rating system for riders and drivers
- ⏰ **Time-based Expiry**: Rides expire automatically if not accepted
- 🔒 **Secure Payments**: Built-in STX payment handling with platform fees
- 📱 **Profile Management**: Driver and rider profile registration

## 🚀 Quick Start

### For Drivers

1. **Register as Driver**
   ```clarity
   (contract-call? .ride-sharing register-driver "John Doe" "Honda Civic 2020")
   ```

2. **Accept Rides**
   ```clarity
   (contract-call? .ride-sharing accept-ride u1)
   ```

3. **Start Ride**
   ```clarity
   (contract-call? .ride-sharing start-ride u1)
   ```

4. **Complete Ride**
   ```clarity
   (contract-call? .ride-sharing complete-ride u1 u800 u900)
   ```

### For Riders

1. **Register as Rider**
   ```clarity
   (contract-call? .ride-sharing register-rider "Jane Smith")
   ```

2. **Create Ride Request**
   ```clarity
   (contract-call? .ride-sharing create-ride "Downtown Mall" "Airport Terminal" u1000000)
   ```

3. **Complete Ride** (when arrived)
   ```clarity
   (contract-call? .ride-sharing complete-ride u1 u850 u950)
   ```

## 📋 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `register-driver` | Register as a driver | name, vehicle |
| `register-rider` | Register as a rider | name |
| `create-ride` | Create new ride request | pickup, destination, fare |
| `accept-ride` | Accept available ride | ride-id |
| `start-ride` | Start accepted ride | ride-id |
| `complete-ride` | Complete ride and release payment | ride-id, rider-rating, driver-rating |
| `cancel-ride` | Cancel ride and refund | ride-id |
| `update-driver-status` | Toggle driver availability | active |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-ride` | Get ride details |
| `get-driver-profile` | Get driver information |
| `get-rider-profile` | Get rider information |
| `get-active-rides-count` | Count active rides |

## 🔄 Ride Lifecycle

```mermaid
graph TD
    A[Rider Creates Ride] --> B[Ride Open]
    B --> C[Driver Accepts]
    C --> D[Ride Accepted]
    D --> E[Driver Starts Ride]
    E --> F[Ride In Progress]
    F --> G[Either Party Completes]
    G --> H[Payment Released]
    H --> I[Ride Completed]
    
    B --> J[Ride Expires]
    D --> K[Cancel Ride]
    F --> K
    K --> L[Refund Rider]
```

## 💡 Key Concepts

### 🏦 Escrow System
- Fare is locked in contract when ride is created
- Released to driver upon completion (minus platform fee)
- Automatically refunded if cancelled

### ⭐ Rating System
- Both parties rate each other (0-1000 scale)
- Ratings are averaged with previous ratings
- Affects user reputation

### ⏱️ Time Management
- Rides expire after 144 blocks (~24 hours) if not accepted
- Auto-completion after 288 blocks (~48 hours) of in-progress status
- Uses `stacks-block-height` for time tracking

### 💰 Fee Structure
- Platform fee: 2% (200 basis points) by default
- Configurable by contract owner
- Deducted from driver payment

## 🛠️ Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Stacks CLI

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## 📊 Contract Stats

- **Total Lines**: 250+ lines of Clarity code
- **Gas Optimized**: Efficient data structures and minimal storage
- **Security**: Input validation and authorization checks
- **Scalability**: Map-based storage for unlimited rides

## 🔐 Security Features

- ✅ Authorization checks on all critical functions
- ✅ Input validation for all parameters
- ✅ Reentrancy protection
- ✅ Overflow/underflow protection
- ✅ Time-based security controls

## 📞 Support

For issues and contributions, please visit the [GitHub repository](https://github.com/TimoBAZ/Ride-Sharing-Without-Middlemen).

---

*Built with ❤️ on Stacks blockchain*
