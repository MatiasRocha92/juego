"""Shared lab hand controls in armature space; no faction-specific pose logic."""
from math import radians,degrees,atan2
from mathutils import Quaternion

FINGERS=('Index','Middle','Ring','Pinky','Thumb')


def hand_frame(rig,hand):
    bones=rig.data.bones
    wrist=bones[hand+'Hand'].head_local.copy()
    index=bones[hand+'HandIndex1'].head_local-wrist
    pinky=bones[hand+'HandPinky1'].head_local-wrist
    palm=index.cross(pinky).normalized()
    if palm.dot(bones[hand+'HandThumb3'].head_local-wrist)<0:palm.negate()
    forward=((index+pinky)/2).normalized()
    return wrist,forward,palm,forward.cross(palm).normalized()


def pose_finger(rig,hand,finger,angles,spread=0):
    palm=hand_frame(rig,hand)[2]
    for i,angle in enumerate(angles,1):
        bone=rig.data.bones[hand+'Hand'+finger+str(i)]
        direction=(bone.tail_local-bone.head_local).normalized()
        axis=direction.cross(palm).normalized()
        inverse=bone.matrix_local.to_quaternion().inverted()
        rotation=Quaternion(inverse@axis,radians(angle))
        if i==1 and spread:rotation=Quaternion(inverse@palm,radians(spread))@rotation
        pose=rig.pose.bones[bone.name]
        pose.rotation_mode='QUATERNION';pose.rotation_quaternion=rotation


def finger_limits(rig,hand,finger):
    """Delta limits compensate for the source rest bend, shared across bodies."""
    if finger=='Thumb':return [(-45,70),(-30,90),(-15,80),(-60,60)]
    previous=hand_frame(rig,hand)[1]
    palm=hand_frame(rig,hand)[2]
    limits=[]
    for i,maximum in enumerate((90,110,85),1):
        bone=rig.data.bones[hand+'Hand'+finger+str(i)]
        direction=(bone.tail_local-bone.head_local).normalized()
        axis=direction.cross(palm).normalized()
        rest=degrees(atan2(axis.dot(previous.cross(direction)),previous.dot(direction)))
        limits.append((-5-rest,maximum-rest));previous=direction
    return limits
