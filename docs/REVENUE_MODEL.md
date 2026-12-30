# WordMaster Revenue Model

Status: product decision draft for the Flutter migration branch.
This document defines the first monetization model; it does not mean payments are implemented or enabled.

## 1. Business model

WordMaster will use a freemium model:
- Free access provides a useful, complete basic learning loop.
- Premium subscription unlocks advanced convenience, personalization, and analytics.
- No payment is required to learn basic vocabulary or complete core practice.

Do not set a subscription price until the product has been tested with real users and local store fees, taxes, and operating costs have been reviewed.

## 2. Free plan

The free plan should include:
- Language and level selection.
- Access to published, reviewed starter learning content.
- Daily vocabulary practice and basic quizzes.
- Basic spaced-repetition review.
- Basic progress view.
- Offline access to downloaded starter content where licensing permits.

Free limits, if needed, should be generous and clearly explained. Do not use deceptive countdowns, hidden charges, or confusing cancellation flows.

## 3. Premium plan

Potential Premium benefits:
- Expanded reviewed learning paths and content packs.
- Advanced personalized study plans.
- Detailed progress and skill reports.
- More flexible vocabulary lists and review controls.
- AI tutor assistance with transparent usage limits.

AI features must have explicit cost controls. Never promise unlimited AI usage until unit economics support it. Premium must not be described as providing expert-reviewed content unless the relevant content has actually passed the review workflow.

## 4. Content and trust

- AI-generated content is draft material only.
- Publish learning content only after the defined review and approval process.
- Show the learning language, level, and content version clearly.
- Do not sell or share learner data for advertising.
- Collect only data needed to provide and improve the service.

## 5. Subscription and payment requirements

Billing is not part of the current starter screen and must not be simulated as a successful purchase.
Before launch:
- Use the official Google Play and Apple App Store billing systems, directly or through a suitable subscription platform.
- Verify purchases and entitlement status securely; never trust a client-only Premium flag.
- Support restore purchases, renewal status, cancellation information, and clear subscription terms.
- Handle refunds and billing errors without blocking access to free learning.
- Complete store policy, tax, privacy, and consumer-law checks for each launch market.

The founder is a minor. Account ownership, contracts, payment provider onboarding, and business/tax arrangements may require a parent or legal guardian and appropriate professional advice.

## 6. Rollout stages

1. Validate the learning experience before charging.
2. Invite a small test group and measure activation, repeat learning, and feedback.
3. Confirm which advanced features users genuinely value.
4. Estimate infrastructure, AI, store, support, and content-review costs.
5. Test a locally appropriate price with adult/legal support.
6. Implement store billing and server-side entitlement verification.
7. Launch Premium only after purchase, restore, cancellation, and failure paths are tested.

## 7. Success metrics

Track privacy-conscious aggregate metrics:
- New users who complete onboarding.
- Learners who complete a first study session.
- Weekly returning learners.
- Lessons and reviews completed.
- Premium conversion and cancellation rates after billing launches.
- Support requests, refunds, and content quality reports.

Do not optimize revenue at the expense of learning outcomes, transparency, or user trust.

## 8. Current implementation status

The Flutter branch currently contains a starter language-selection screen and language catalogue. It does not yet contain authentication, a backend, subscription billing, purchase verification, or a production-ready content-review system. Those are future implementation milestones, not completed features.
