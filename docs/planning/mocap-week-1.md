# Week 1: orientation and 3D mental model

Working document. Steps 0 and 1 of [mocap-learning.md](mocap-learning.md). About 12–16 hours. Film nothing yet.

This week is a 3D mental model. Orbit a scene, move and rotate objects, parent a child to a parent, and see that the forearm follows the shoulder. It is not character modeling, sculpting, or the Blender donut.

## Checklist

- [ ] Orientation: name the tools, install Blender, open Unity
- [ ] Blender window: orbit, move, and rotate
- [ ] Parenting: rotate a parent and see the child follow
- [ ] Box figure: rotate a shoulder and the arm follows
- [ ] Axis check: Z is up in Blender, Y is up in Unity

## 0. Orientation

About 2–3 hours. No toy.

A video is pictures. A 3D character is a skeleton with a body drawn on it. Pose software looks at each frame and guesses where the joints are.

- **MediaPipe** is Google’s free pose detector. It runs locally in Python and returns 33 body points per frame.
- **v2bm** is a community tool that runs MediaPipe and writes a moving skeleton into Blender. It is a shortcut, not a different kind of capture.
- **Blender** is where you inspect and clean that skeleton.
- **Unity** is where a game character plays the cleaned motion.

Install Blender 5.2 LTS from [blender.org](https://www.blender.org/download/lts/) or `brew install --cask blender@lts`. Confirm Unity 6000.3 opens. Skim [figure.md](../figure.md).

A 3-button mouse helps. On a Mac trackpad, turn on Emulate 3 Button Mouse in Blender preferences.

You can direct the work when you can say, in one sentence each, what MediaPipe, Blender, and Unity do in this pipeline.

## 1. 3D mental model

Rest of week 1.

Learn: mesh vs skeleton, parent and child transforms, local vs world space, rest pose, camera, and light. Unity is left-handed Y-up. Blender is right-handed Z-up. Axis flips are a normal bug. Degrees are enough this week. Know the word quaternion. Leave the math.

Every later bug is a transform, axis, or rest-pose bug.

### Sequence

1. Orientation, 2–3 hours. Phase 0 above.
2. Blender window, 3–4 hours. Watch one beginner interface lesson and copy every click.
3. Parenting, 1–2 hours. Parent boxes. Rotate the parent. Watch the child follow.
4. Box figure toy, 4–6 hours. Build the figure below. Rotate a shoulder. The arm follows.
5. Axis check, 1 hour. In Blender, Z is up. Open Unity, confirm Y is up. Write that down.

### Courses

Use one interface course, not all of them. A short formatted course is useful for the Blender window. After that, the box figure is the better teacher. Open a course again only when a shortcut is missing.

- **Primary video:** Grant Abbitt, [Blender 5 Complete Beginners Guide, Part 1, The Interface](https://youtu.be/kVcY7K-JA1Y). Free. About 15 minutes of teaching plus a floor-and-objects challenge. Stop after Part 1. Later parts move into modeling.
- **Official backup:** [Blender Fundamentals 4.5 LTS](https://studio.blender.org/training/blender-fundamentals-45-lts/), First Steps and viewport navigation. Free text plus short video. Built for 4.5; still usable on 5.2. Some later chapters want a Studio login.
- **Parenting reference:** [Blender manual, Parenting Objects](https://docs.blender.org/manual/en/latest/scene_layout/object/editing/parent.html). Read the Object Parent section only.
- **Local vs world, if the words still feel fuzzy:** [Discover three.js, Transformations](https://discoverthreejs.com/book/first-steps/transformations/). Free. Read for the idea, ignore the JavaScript.

Paid courses are optional. A paid Blender course this week would spend hours on modeling this path skips.

### Skip

- Blender Guru’s donut. Modeling, materials, and rendering. About 4 hours. Wrong skill for this week.
- GameDev.tv “Get Started With Blender.” Same modeling path.
- Sculpting, UV unwrapping, lighting, rendering.
- Quaternion math.
- The full Blender Studio Fundamentals course. It covers modeling through compositing. Use only the first chapters.

### Toy

In a new Blender file:

- Add boxes for pelvis, torso, head, upper arm, forearm.
- Parent forearm to upper arm, upper arm to torso, torso to pelvis, head to torso.
- Rotate the upper arm. The forearm must follow. The other arm must stay put.
- Switch local vs global transform. Move the forearm in local space, then in world space. Notice the difference.

You can direct the work when you can point at a joint, say which way is up in Blender and in Unity, and explain why the forearm moves when the shoulder turns.
