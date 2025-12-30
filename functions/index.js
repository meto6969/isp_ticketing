const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

// هذه الفنكشن تُستدعى تلقائياً عند إضافة تذكرة جديدة
exports.sendTicketNotification = functions.firestore
    .document("tickets/{ticketId}")
    .onCreate(async (snap, context) => {
        const data = snap.data();
        const techName = data.technician; // اسم الفني بالعربي مثل ما تخزنه في التذكرة
        const customerName = data.customerName || "";
        const operationType = data.operationType || "تذكرة جديدة";

        if (!techName) {
            console.log("No technician on ticket, skipping notification");
            return;
        }

        // البحث عن المستخدم في users حيث name == techName
        const usersSnap = await admin.firestore()
            .collection("users")
            .where("name", "==", techName)
            .limit(1)
            .get();

        if (usersSnap.empty) {
            console.log("No user document for technician:", techName);
            return;
        }

        const userDoc = usersSnap.docs[0];
        const token = userDoc.get("fcmToken");

        if (!token) {
            console.log("No fcmToken for technician:", techName);
            return;
        }

        const payload = {
            notification: {
                title: "تذكرة جديدة",
                body: `${operationType} - ${customerName}`,
            },
            data: {
                ticketId: context.params.ticketId,
                technician: techName,
            },
        };

        try {
            const response = await admin.messaging().sendToDevice(token, payload);
            console.log("Notification sent:", response);
        } catch (error) {
            console.error("Error sending notification:", error);
        }
    });
