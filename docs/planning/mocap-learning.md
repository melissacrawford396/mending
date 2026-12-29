# Mocap and 3D learning

Working document. This is a learning path, not a Mending feature spec. It does not change the app, the Unity figure, or clip recording.

This sits next to [README.md](README.md). The later-work note on mocap lives there. This file is the weeks of study that come before any of that work.

Pace: 12 or more hours a week. About 10–12 weeks, roughly 130–160 hours. Each phase ends with a toy you can show.

## End goal

Film yourself doing a yoga or exercise pose. Turn that video into motion. Play that motion on a 3D body. Put the result in Mending as:

- One clip per exercise, so each movement has a visual.
- Connected clips for a routine a person can follow.

Later, the same motion should play on any 3D body with human proportions. A hat is a separate object attached to the head bone, so it follows the head. A special hat, such as a Christmas hat, can be a paid unlock. Store billing stays later.

## Where Mending is now

Mending records short MP4s of a custom Unity figure. Clips are hand-authored hinge and raise keys in [MovementClip.cs](../../unity/Mending/Assets/Scripts/Figure/MovementClip.cs). The catalog has 30 movements. Five have clips. Play walks a routine one exercise at a time and shows that exercise’s clip. The phone plays video. It does not run Unity.

The current figure is a good first 3D toy. Read [figure.md](../figure.md). It is not a Humanoid rig, so a mocap file will not drop onto it. Learn the industry pipeline first. Mapping that pipeline back onto Mending is a later decision.

Capture stays local and free. Paid video-to-FBX services stay a later comparison.

## Learning order

1. Short orientation and 3D primer, so later bugs have names.
2. Unity Humanoid playback, so you can see a character move and spot bad motion.
3. Blender cleanup, so you can fix that motion.
4. Local pose capture, so you can make the motion from your own video.

Treat the pipeline as ETL:

- Extract: video in, joint positions out.
- Transform: smooth, pin feet, retarget onto a character.
- Load: play the clip in Unity, then record an MP4 the way Mending already does.

## 0. Orientation

First few hours of week 1. No toy. Film nothing yet.

A video is pictures. A 3D character is a skeleton with a body drawn on it. Pose software looks at each frame and guesses where the joints are.

- **MediaPipe** is Google’s free pose detector. It runs locally in Python and returns 33 body points per frame.
- **v2bm** is a community tool that runs MediaPipe and writes a moving skeleton into Blender. It is a shortcut, not a different kind of capture.
- **Blender** is where you inspect and clean that skeleton.
- **Unity** is where a game character plays the cleaned motion.

Install Blender. Confirm Unity 6000.3 opens. Skim [figure.md](../figure.md).

You can direct the work when you can say, in one sentence each, what MediaPipe, Blender, and Unity do in this pipeline.

## 1. 3D mental model

Rest of week 1. About 12–16 hours, including orientation.

Learn: mesh vs skeleton, parent and child transforms, local vs world space, degrees vs quaternions, rest pose, camera, and light. Unity is left-handed Y-up. Blender is right-handed Z-up. Axis flips are a normal bug.

Toy: in Blender, a stick figure of boxes. Rotate a shoulder and watch the arm follow.

Every later bug is a transform, axis, or rest-pose bug.

You can direct the work when you can point at a joint, say which way is up in Blender and in Unity, and explain why the forearm moves when the shoulder turns.

## 2. Unity, Humanoid playback, and enough C#

Weeks 2–3. About 20–24 hours.

Learn: scene, GameObject, component, prefab, Play mode, `Update`, Inspector. Bones, skin weights, T-pose, Unity Humanoid Avatar, Mixamo clips, a simple Animator Controller, looping, root motion. Enough C# to read the current figure scripts.

Toy: open [unity/Mending](../../unity/Mending), press Play, pose the existing figure. Read [CuteFigure.cs](../../unity/Mending/Assets/Scripts/Figure/CuteFigure.cs) and [JointControl.cs](../../unity/Mending/Assets/Scripts/Figure/JointControl.cs). Then a separate Unity project: two free Humanoid bodies with different proportions play the same Mixamo walk. Attach a simple hat to the head bone.

This is the “same motion, any human body, swap a hat” requirement. Seeing a clip play here is how you will later judge mocap. Paid unlocks are a later Flutter and store problem.

You can direct the work when you can import a Humanoid clip, play it on two bodies, and say why the current Mending figure cannot take that clip.

## 3. Blender rigging and cleanup

Weeks 3–5. About 16–20 hours.

Learn: armatures, forward vs inverse kinematics, Graph Editor curves, smoothing jitter, pinning a foot or hand during a hold, baking, FBX export with the axis conversion Unity expects.

Toy: take the Mixamo walk from phase 2 into Blender, nudge one curve, pin a foot, export FBX, play it again in Unity.

Mocap always needs cleanup. See a bad curve before you generate one from video.

You can direct the work when you can open a clip in the Graph Editor, name a jittery curve, pin a sliding foot, and get the clip back into Unity.

## 4. See pose from a video

Weeks 5–6. About 12–16 hours.

Learn: 2D landmarks vs 3D world landmarks, confidence, occlusion, camera angle. MediaPipe’s 33 points, including the weak feet and hands. Smoothing a time series. Filling frames where a joint was not seen. `scipy.signal` is enough for a first smoother.

Toy: a small Python script you can read. Film a 10-second shoulder circle and a squat, side view and 45-degree view. Draw the skeleton on the video. Plot one joint angle over time.

Then, as a comparison, run the same clip through v2bm if it still installs cleanly, and open the result in Blender. Keep the Python script as the thing you understand. Use v2bm only if it saves time.

You can direct the work when you can look at a landmark plot and say whether the failure is occlusion, left-right swap, jitter, or a bad camera angle.

## 5. Landmarks to a skeleton a game can play

Weeks 6–8. About 20–24 hours. This phase takes the longest.

Learn: joint positions vs joint rotations, BVH, Blender as the bridge, FBX export, Unity Humanoid import. Unity does not import BVH. Convert in Blender.

Toy: MediaPipe or v2bm output, then a Blender armature, then a cleaned FBX. The Mixamo body from phase 2 does your squat.

Depth from one camera is guessed. Feet slide. Knees pop.

You can direct the work when one of your own clips plays on a Humanoid body, even if the feet still need cleanup.

## 6. Film yoga and exercise on purpose

Weeks 8–9. About 16–20 hours.

Learn: the capture recipe below, holds vs transitions, and what single-camera capture cannot do well.

Toy: capture three Mending-like moves of rising difficulty.

- Easy: large arm circles.
- Medium: ankle stretch or lunge.
- Hard: a floor pose such as dead bug or plank.

Write down which ones are usable after cleanup.

Stay local. If a clip is unusable, try a second open model such as WHAM or 4DHumans only as a comparison, still on your machine.

You can direct the work when you can look at a new exercise and say whether a single phone camera is likely to capture it.

## 7. Cleanup and a second body

Weeks 9–10. About 12–16 hours.

Learn: smoothing, foot lock, looping a hold, trimming a clip, baking root motion so the figure stays on the mat.

Toy: clean one clip in Blender. Play it on both Humanoid bodies from phase 2. Same motion, different proportions, hat still on the head.

You can direct the work when one cleaned clip plays on two bodies and the hat stays on the head.

## 8. From Unity playback to a Mending-style video

Weeks 10–11. About 8–12 hours.

Learn: fixed camera, record Play mode, MP4, thumbnail. Mending already does this with [scripts/record-clips.sh](../../scripts/record-clips.sh).

Toy: record one cleaned clip to MP4 in the toy Unity project. Do not replace Mending visuals unless you later ask.

You can direct the work when you can take a Unity clip and produce an MP4 and a still, without touching the Mending catalog.

## 9. Routines as connected motion

Weeks 11–12. About 8–12 hours.

Learn: one clip per exercise vs one long take. Trimming, holds, a rest pose between moves, and a simple Animator sequence from pose to pose. Blend trees can wait.

Toy: film two exercises back to back. Split into two clips, then also keep one combined clip. Watch both in Unity.

Today a routine is a list of slots, each with its own visual. Note what Play would need later.

You can direct the work when you can say whether a routine should be one long clip or a chain of exercise clips, and why.

## Capture rules

One phone. A small room. No multi-tripod calibration.

- Full body in frame, including feet.
- Camera at about 45 degrees, not only straight-on.
- Form-fitting, high-contrast clothing against a clean background.
- Bright, even light. Avoid motion blur.
- 60 fps if the phone can. 30 fps is usable.
- Move slowly. Hold the pose for a beat.
- Film a second take from the side when a limb hides behind the body.

## Limits of free single-camera mocap

A single camera guesses depth. That guess fails first on:

- Floor work, where the body hides itself.
- Crossed limbs.
- Inversions.
- Fingers and toes.
- Fast spins.

Feet slide. Joints jitter. Left and right swap. Cleanup is part of the pipeline, not a sign that the capture failed.

MediaPipe is trained with yoga and fitness in view, and it still drops accuracy on the ground. A pretty overlay on the video is not the same as a clip a 3D body can play.

## Skip

- 3D sculpting and custom character modeling. Use free pre-rigged Humanoid bodies.
- Custom shaders and advanced lighting.
- Ragdoll physics. Yoga clips are animation curves.
- Multi-camera capture and calibration boards.
- Animator blend trees until routine transitions need them.

## Resources

- Unity Learn: Unity Essentials, then the Junior Programmer animation and state-machine modules.
- Blender: a short rigging and animation fundamentals course, plus the Graph Editor docs.
- [MediaPipe Pose Landmarker](https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker).
- Mixamo, for free Humanoid bodies and a walk clip.
- The current Mending figure: [figure.md](../figure.md), then Play in Unity.

## Glossary

- **Mesh.** The visible body. Triangles with a surface.
- **Skeleton / armature / rig.** The bones that move the mesh. Rig also means the setup that makes those bones usable.
- **Bone.** One segment of the skeleton. A child bone follows its parent.
- **Skin weights.** How much each bone pulls each vertex of the mesh.
- **Rest pose / T-pose / bind pose.** The pose the skeleton and mesh were joined in. Motion is measured from here.
- **Transform.** Position, rotation, and scale. Local is relative to the parent. World is relative to the scene.
- **Quaternion.** A rotation stored as four numbers. Avoids some flips that Euler angles cause.
- **Humanoid.** Unity’s standard human bone map. A Humanoid clip can play on any Humanoid body.
- **Avatar.** Unity’s mapping from a model’s bones onto that Humanoid map.
- **Retarget.** Play one skeleton’s motion on another skeleton with different proportions.
- **Animator Controller.** Unity’s state machine for which clip plays.
- **Root motion.** Movement of the whole body through the scene, stored in the clip.
- **FK.** Forward kinematics. You rotate a joint, and the limb follows.
- **IK.** Inverse kinematics. You place a hand or foot, and the joints solve to reach it.
- **Landmark.** One guessed body point in a video frame, with a confidence score.
- **BVH.** A common mocap file: a skeleton plus rotation curves. Blender reads it. Unity does not.
- **FBX.** The model and animation file Unity imports.
- **MediaPipe.** Google’s free local pose detector. 33 body points per frame.
- **v2bm.** A community MediaPipe-to-Blender shortcut.
- **Hat on a bone.** A separate object attached to the head bone, so it follows the head.

## Later

Parked on purpose.

- Paid capture services, after the local path hits a wall.
- In-app 3D instead of MP4.
- A cosmetic store, including a paid hat.
- Auto-detect which exercise a filmed session contains.
- Mapping mocap onto the current Mending figure, or replacing that figure with a Humanoid body.
- FreeMoCap and other multi-camera setups.

## First week

Read the orientation section. Install Blender. Confirm Unity 6000.3 opens. Do phase 1’s box figure. Film nothing yet.
