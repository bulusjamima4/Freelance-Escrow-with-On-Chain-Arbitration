# 💼 Freelance Escrow with On-Chain Arbitration

A secure, decentralized escrow system for freelance work with milestone-based payments and community-driven dispute resolution.

## 🚀 Features

- 📋 **Milestone-based Escrow**: Break projects into manageable milestones
- 💰 **Secure Payments**: Funds locked in smart contract until release
- ⚖️ **On-Chain Arbitration**: Community arbitrators resolve disputes
- 🔒 **Stake-based Governance**: Arbitrators stake STX for voting rights
- 📊 **Reputation System**: Track arbitrator performance over time

## 🛠️ How It Works

### For Clients 👨‍💼

1. **Create Escrow**: Lock project funds with milestone structure
2. **Set Milestones**: Define deliverables and payment amounts
3. **Review Work**: Approve completed milestones
4. **Release Payment**: Funds automatically transfer to freelancer

### For Freelancers 👩‍💻

1. **Accept Project**: Receive escrow details from client
2. **Submit Work**: Mark milestones as completed
3. **Get Paid**: Receive payments upon client approval
4. **Raise Disputes**: Contest unfair milestone rejections

### For Arbitrators 🏛️

1. **Stake STX**: Register as arbitrator with collateral
2. **Vote on Disputes**: Review evidence and cast votes
3. **Earn Reputation**: Build credibility through fair decisions
4. **Manage Stake**: Add/withdraw stake based on performance

## 📖 Usage

### Creating an Escrow

```clarity
(contract-call? .freelance-escrow create-escrow 
  'SP1ABC...FREELANCER 
  u1000000  ; 1000 STX total
  u3)       ; 3 milestones
```

### Setting Up Milestones

```clarity
(contract-call? .freelance-escrow set-milestone 
  u1              ; escrow-id
  u1              ; milestone-id
  u300000         ; 300 STX
  "Design mockups")
```

### Submitting Work

```clarity
(contract-call? .freelance-escrow submit-milestone u1 u1)
```

### Approving & Releasing Payment

```clarity
(contract-call? .freelance-escrow approve-milestone u1 u1)
(contract-call? .freelance-escrow release-payment u1 u1)
```

### Becoming an Arbitrator

```clarity
(contract-call? .freelance-escrow register-arbitrator u100000) ; Stake 100 STX
```

### Raising a Dispute

```clarity
(contract-call? .freelance-escrow raise-dispute 
  u1 u1 
  "Work does not match requirements")
```

### Voting on Disputes

```clarity
(contract-call? .freelance-escrow vote-dispute u1001 true) ; Vote in favor
```

## 🔍 Read-Only Functions

- `get-escrow` - View escrow details
- `get-milestone` - Check milestone status  
- `get-dispute` - Review dispute information
- `get-arbitrator` - Check arbitrator stats

## 🏗️ Contract States

### Escrow Status
- `active` - Escrow is running
- `completed` - All milestones finished
- `disputed` - Under arbitration review

### Milestone Progression
- Created → Submitted → Approved → Released

### Dispute Resolution
- Raised → Voted → Resolved

## 🔐 Security Features

- ✅ Authorization checks for all state changes
- ✅ Funds locked in contract until milestone completion
- ✅ Arbitrator staking prevents malicious voting
- ✅ Multi-signature dispute resolution process
- ✅ Automatic penalty system for bad actors

## 🚀 Getting Started

1. Deploy the contract using Clarinet
2. Register as an arbitrator (optional)
3. Create your first escrow project
4. Set milestones and start collaborating safely!

---

*Built with ❤️ using Clarity smart contracts on Stacks*
