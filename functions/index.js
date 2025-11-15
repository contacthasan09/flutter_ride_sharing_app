const functions = require('firebase-functions');
const admin = require('firebase-admin');
const GeoFirestore = require('geofirestore').GeoFirestore;

admin.initializeApp();

const db = admin.firestore();
const geoFirestore = new GeoFirestore(db);

// Send push notification to drivers
exports.sendRideRequestNotification = functions.firestore
  .document('rides/{rideId}')
  .onCreate(async (snapshot, context) => {
    const ride = snapshot.data();
    
    if (ride.status !== 'requested') {
      return null;
    }

    // Get nearby drivers using GeoFirestore
    const driversRef = geoFirestore.collection('driver_locations');
    const query = driversRef
      .near({
        center: new admin.firestore.GeoPoint(
          ride.pickupLocation.latitude,
          ride.pickupLocation.longitude
        ),
        radius: 5, // 5km radius
      })
      .where('isAvailable', '==', true)
      .where('vehicleType', '==', ride.vehicleType);

    const drivers = await query.get();

    const notifications = [];
    const fcmTokens = [];

    drivers.docs.forEach((driverDoc) => {
      const driver = driverDoc.data();
      notifications.push({
        userId: driver.driverId,
        title: 'New Ride Request',
        body: `New ${ride.vehicleType} ride available - ${ride.fare} Taka`,
        type: 'ride_request',
        rideId: ride.rideId,
        createdAt: Date.now(),
        read: false,
      });

      // Get FCM token for driver
      db.collection('users').doc(driver.driverId).get()
        .then((userDoc) => {
          if (userDoc.exists && userDoc.data().fcmToken) {
            fcmTokens.push(userDoc.data().fcmToken);
          }
        });
    });

    // Save notifications
    const batch = db.batch();
    notifications.forEach(notification => {
      const ref = db.collection('notifications').doc();
      batch.set(ref, notification);
    });
    await batch.commit();

    // Send push notifications
    if (fcmTokens.length > 0) {
      const message = {
        notification: {
          title: 'New Ride Request',
          body: `New ${ride.vehicleType} ride available`,
        },
        data: {
          rideId: ride.rideId,
          type: 'ride_request',
          click_action: 'FLUTTER_NOTIFICATION_CLICK',
        },
        tokens: fcmTokens,
      };

      await admin.messaging().sendMulticast(message);
    }

    return null;
  });

// Update driver location with geohash
exports.updateDriverLocation = functions.firestore
  .document('driver_locations/{driverId}')
  .onWrite(async (change, context) => {
    const driverData = change.after.data();
    
    if (!driverData || !driverData.location) {
      return null;
    }

    // Add to GeoFirestore for spatial queries
    const geoDoc = geoFirestore.collection('driver_locations').doc(context.params.driverId);
    
    await geoDoc.set({
      ...driverData,
      coordinates: new admin.firestore.GeoPoint(
        driverData.location.latitude,
        driverData.location.longitude
      ),
    });

    return null;
  });

// Handle ride completion
exports.handleRideCompletion = functions.firestore
  .document('rides/{rideId}')
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();

    if (before.status !== 'completed' && after.status === 'completed') {
      // Send notification to user
      const userDoc = await db.collection('users').doc(after.userId).get();
      
      if (userDoc.exists && userDoc.data().fcmToken) {
        const message = {
          token: userDoc.data().fcmToken,
          notification: {
            title: 'Ride Completed',
            body: `Your ride has been completed. Fare: ${after.fare} Taka`,
          },
          data: {
            rideId: after.rideId,
            type: 'ride_completed',
          },
        };

        await admin.messaging().send(message);
      }

      // Make driver available again
      await db.collection('driver_locations').doc(after.driverId).update({
        isAvailable: true,
        updatedAt: Date.now(),
      });
    }

    return null;
  });