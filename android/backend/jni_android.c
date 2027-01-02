#include <jni.h>
#include <string.h>
#include <stdlib.h>
#include "_cgo_export.h"

// Use UTF-8 bytes both ways. JNI modified UTF-8 corrupts non-BMP song titles.
JNIEXPORT jbyteArray JNICALL Java_app_unora_music_Bridge_call(
    JNIEnv *env, jobject self, jlong id, jbyteArray payload) {
    jsize n = (*env)->GetArrayLength(env,payload);
    if (n > 8*1024*1024) return NULL;
    char *buf = malloc(n+1);
    if (!buf) return NULL;
    (*env)->GetByteArrayRegion(env,payload,0,n,(jbyte*)buf);
    char *result = unoraCall(id,buf,n);
    free(buf);
    if (!result) return NULL;
    n = strlen(result);
    jbyteArray reply = (*env)->NewByteArray(env,n);
    if (reply) (*env)->SetByteArrayRegion(env,reply,0,n,(jbyte*)result);
    free(result);
    return reply;
}
JNIEXPORT void JNICALL Java_app_unora_music_Bridge_cancel(JNIEnv *env, jobject self, jlong id) {
    unoraCancel(id);
}
