/**
 * Firebase Cloud Functions for DigiKarar
 * Handles FCM notification sending and server-side logic
 * 
 * Deploy with: firebase deploy --only functions
 * Region: asia-south1 (Mumbai, India)
 */

const functions = require('firebase-functions');
const admin = require('firebase-admin');

// Initialize with Mumbai region for Indian users
const regionalFunctions = functions.region('asia-south1');

admin.initializeApp();

/**
 * Send FCM notification when a new notification document is created
 * Triggered by Firestore write to 'notifications' collection
 */
exports.sendNotification = regionalFunctions.firestore
    .document('notifications/{notificationId}')
    .onCreate(async (snap, context) => {
        const notification = snap.data();

        // Check if already sent
        if (notification.sent) {
            return null;
        }

        const { fcmToken, title, body, type, data } = notification;

        if (!fcmToken) {
            console.error('No FCM token provided');
            return null;
        }

        // Helper function to convert all data values to strings (FCM requirement)
        const stringifyData = (obj) => {
            const result = {};
            for (const key in obj) {
                if (obj.hasOwnProperty(key)) {
                    const value = obj[key];
                    result[key] = value !== null && value !== undefined ? String(value) : '';
                }
            }
            return result;
        };

        // Prepare message payload
        const message = {
            token: fcmToken,
            notification: {
                title: title,
                body: body,
            },
            data: stringifyData({
                type: type,
                ...data,
                timestamp: Date.now().toString(),
            }),
            // Android specific options
            android: {
                priority: type === 'account_locked' || type === 'pin_changed' || type === 'sensitive_info'
                    ? 'high'
                    : 'normal',
                notification: {
                    sound: 'default',
                    channelId: 'digikarar_channel',
                },
            },
            // iOS specific options
            apns: {
                payload: {
                    aps: {
                        sound: 'default',
                        badge: 1,
                    },
                },
            },
        };

        try {
            const response = await admin.messaging().send(message);
            console.log('✅ Successfully sent message:', response);

            // Mark notification as sent
            await snap.ref.update({
                sent: true,
                sentAt: admin.firestore.FieldValue.serverTimestamp(),
                messageId: response,
            });

            return response;
        } catch (error) {
            console.error('❌ Error sending message:', error);

            // Update notification with error
            await snap.ref.update({
                sent: false,
                error: error.message,
                errorAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            return null;
        }
    });

/**
 * Trigger notification when a new agreement is created
 */
exports.onAgreementCreated = regionalFunctions.firestore
    .document('agreements/{agreementId}')
    .onCreate(async (snap, context) => {
        const agreement = snap.data();
        const { creatorPhone, worker, client, agreementTitle, agreementId } = agreement;

        // Determine recipient (the one who didn't create it)
        const recipientPhone = worker.phone === creatorPhone ? client.phone : worker.phone;
        const senderName = worker.phone === creatorPhone ? worker.name : client.name;

        // Normalize recipient phone number
        const normalizedRecipientPhone = normalizePhoneNumber(recipientPhone);

        // Get recipient's FCM token
        const userDoc = await admin.firestore()
            .collection('users')
            .doc(normalizedRecipientPhone)
            .get();

        const fcmToken = userDoc.data()?.fcmToken;

        if (!fcmToken) {
            console.log(`No FCM token for user: ${normalizedRecipientPhone}`);
            return null;
        }

        // Create notification document (will trigger sendNotification function)
        await admin.firestore().collection('notifications').add({
            to: normalizedRecipientPhone,
            fcmToken: fcmToken,
            title: '📄 New Agreement Received',
            body: `${senderName} sent you an agreement: "${agreementTitle || 'Work Agreement'}"`,
            type: 'agreement_received',
            data: {
                agreementId: agreementId,
                senderName: senderName,
                action: 'view_agreement',
            },
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            sent: false,
        });

        return null;
    });

/**
 * Normalize phone number by removing +91 prefix if present
 */
function normalizePhoneNumber(phoneNumber) {
    if (phoneNumber && phoneNumber.startsWith('+91')) {
        return phoneNumber.substring(3);
    }
    return phoneNumber;
}

/**
 * Trigger notification when agreement status changes
 */
exports.onAgreementStatusChange = regionalFunctions.firestore
    .document('agreements/{agreementId}')
    .onUpdate(async (change, context) => {
        const before = change.before.data();
        const after = change.after.data();

        // Check if status changed
        if (before.status === after.status) {
            return null;
        }

        const { status, creatorPhone, worker, client, agreementTitle, agreementId } = after;

        // Determine who to notify based on status change
        let recipientPhones = [];
        let title = '', body = '';

        switch (status) {
            case 'active':
                // Agreement accepted - notify the creator (who sent the agreement)
                title = '✅ Agreement Accepted';
                body = `Your agreement "${agreementTitle || 'Work Agreement'}" has been accepted and is now active.`;
                recipientPhones = [creatorPhone];
                break;
            case 'completed':
                // Agreement completed - notify BOTH parties
                title = '🎉 Agreement Completed';
                body = `The agreement "${agreementTitle || 'Work Agreement'}" has been marked as completed.`;
                recipientPhones = [worker.phone, client.phone];
                break;
            case 'rejected':
                // Agreement rejected - notify the creator (who sent the agreement)
                title = '❌ Agreement Rejected';
                body = `Your agreement "${agreementTitle || 'Work Agreement'}" was rejected.`;
                recipientPhones = [creatorPhone];
                break;
            default:
                return null;
        }

        // Send notifications to all recipients
        for (const phone of recipientPhones) {
            const normalizedPhone = normalizePhoneNumber(phone);

            // Get user's FCM token
            const userDoc = await admin.firestore()
                .collection('users')
                .doc(normalizedPhone)
                .get();

            const fcmToken = userDoc.data()?.fcmToken;

            if (!fcmToken) {
                console.log(`No FCM token for user: ${normalizedPhone}`);
                continue; // Skip this user and continue with others
            }

            // Create notification document
            await admin.firestore().collection('notifications').add({
                to: normalizedPhone,
                fcmToken: fcmToken,
                title: title,
                body: body,
                type: 'agreement_status_changed',
                data: {
                    agreementId: agreementId,
                    newStatus: status,
                    action: 'view_agreement',
                },
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
                sent: false,
            });
        }

        return null;
    });

/**
 * Clean up old sent notifications (run daily)
 */
exports.cleanupOldNotifications = regionalFunctions.pubsub
    .schedule('every 24 hours')
    .onRun(async (context) => {
        const thirtyDaysAgo = new Date();
        thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

        const snapshot = await admin.firestore()
            .collection('notifications')
            .where('sentAt', '<', thirtyDaysAgo)
            .get();

        const batch = admin.firestore().batch();
        snapshot.docs.forEach((doc) => {
            batch.delete(doc.ref);
        });

        await batch.commit();
        console.log(`🗑️ Deleted ${snapshot.size} old notifications`);

        return null;
    });
